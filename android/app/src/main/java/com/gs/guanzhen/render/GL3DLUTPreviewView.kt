package com.gs.guanzhen.render

import android.content.Context
import android.graphics.SurfaceTexture
import android.opengl.GLES11Ext
import android.opengl.GLES30
import android.opengl.GLSurfaceView
import android.util.Log
import android.view.Surface
import androidx.camera.core.Preview
import androidx.camera.core.SurfaceRequest
import com.gs.guanzhen.core.FilmLUTCatalog
import com.gs.guanzhen.core.FilmOpticsSettings
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.util.concurrent.Executor
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10

/**
 * 60fps OpenGL ES 3.0 零拷贝 65³ 硬件 3D LUT 实时取景渲染器
 * - 直接绑定 CameraX Preview SurfaceProvider 到 SurfaceTexture (GL_TEXTURE_EXTERNAL_OES)
 * - 自动通过 SurfaceTexture Transform Matrix 适配竖屏/左横屏/右横屏/前置镜像
 * - 单 Pass 完成 65³ GL_TEXTURE_3D 三线性插值 + 色温 + 有机影调 + 高光晕影 + 光学暗角
 */
class GL3DLUTPreviewView(context: Context) : GLSurfaceView(context) {
    private val renderer = LUTGLRenderer(context)

    init {
        setEGLContextClientVersion(3)
        setRenderer(renderer)
        renderMode = RENDERMODE_WHEN_DIRTY
    }

    fun surfaceProvider(executor: Executor): Preview.SurfaceProvider =
        Preview.SurfaceProvider { request: SurfaceRequest ->
            renderer.bindSurfaceRequest(request, executor) {
                requestRender()
            }
        }

    fun updateLook(lutId: String?, optics: FilmOpticsSettings, isToneEnabled: Boolean) {
        renderer.updateLook(lutId, optics, isToneEnabled)
        requestRender()
    }

    fun release() {
        renderer.release()
    }
}

private class LUTGLRenderer(private val context: Context) : GLSurfaceView.Renderer {
    private var program = 0
    private var oesTextureId = 0
    private var lutTextureId = 0
    private var surfaceTexture: SurfaceTexture? = null
    private var activeSurface: Surface? = null
    private var pendingRequest: SurfaceRequest? = null
    private var pendingExecutor: Executor? = null
    private var frameAvailableCallback: (() -> Unit)? = null

    private val stMatrix = FloatArray(16)
    @Volatile private var updateTexFlag = false

    @Volatile private var desiredLutId: String? = null
    @Volatile private var desiredOptics: FilmOpticsSettings = FilmOpticsSettings()
    @Volatile private var desiredToneEnabled: Boolean = true
    private var loadedLutId: String? = null
    private var hasValidLut: Boolean = false

    private val quadBuffer: FloatBuffer = ByteBuffer.allocateDirect(4 * 4 * 4)
        .order(ByteOrder.nativeOrder())
        .asFloatBuffer()
        .apply {
            // x, y, u, v
            put(
                floatArrayOf(
                    -1f, -1f, 0f, 0f,
                     1f, -1f, 1f, 0f,
                    -1f,  1f, 0f, 1f,
                     1f,  1f, 1f, 1f
                )
            )
            position(0)
        }

    fun bindSurfaceRequest(request: SurfaceRequest, executor: Executor, onFrame: () -> Unit) {
        frameAvailableCallback = onFrame
        val st = surfaceTexture
        if (st != null) {
            provideSurface(st, request, executor)
        } else {
            pendingRequest = request
            pendingExecutor = executor
        }
    }

    private fun provideSurface(st: SurfaceTexture, request: SurfaceRequest, executor: Executor) {
        val res = request.resolution
        st.setDefaultBufferSize(res.width, res.height)
        activeSurface?.release()
        val surface = Surface(st)
        activeSurface = surface
        request.provideSurface(surface, executor) {
            // Released when CameraX tears down preview
        }
    }

    fun updateLook(lutId: String?, optics: FilmOpticsSettings, isToneEnabled: Boolean) {
        desiredLutId = lutId
        desiredOptics = optics
        desiredToneEnabled = isToneEnabled
    }

    fun release() {
        activeSurface?.release()
        activeSurface = null
        surfaceTexture?.release()
        surfaceTexture = null
    }

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        program = buildProgram(VERTEX_SHADER, FRAGMENT_SHADER)

        val texIds = IntArray(2)
        GLES30.glGenTextures(2, texIds, 0)
        oesTextureId = texIds[0]
        lutTextureId = texIds[1]

        GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, oesTextureId)
        GLES30.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)

        GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, lutTextureId)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_R, GLES30.GL_CLAMP_TO_EDGE)

        val st = SurfaceTexture(oesTextureId)
        st.setOnFrameAvailableListener {
            updateTexFlag = true
            frameAvailableCallback?.invoke()
        }
        surfaceTexture = st

        val req = pendingRequest
        val exec = pendingExecutor
        if (req != null && exec != null) {
            pendingRequest = null
            pendingExecutor = null
            provideSurface(st, req, exec)
        }
    }

    override fun onSurfaceChanged(gl: GL10?, width: Int, height: Int) {
        GLES30.glViewport(0, 0, width, height)
    }

    override fun onDrawFrame(gl: GL10?) {
        val st = surfaceTexture ?: return
        if (updateTexFlag) {
            st.updateTexImage()
            st.getTransformMatrix(stMatrix)
            updateTexFlag = false
        }

        val targetLut = if (desiredToneEnabled && desiredLutId != null && desiredLutId != FilmLUTCatalog.NATURAL_ID) {
            desiredLutId
        } else null

        if (targetLut != loadedLutId) {
            loadedLutId = targetLut
            hasValidLut = if (targetLut != null) uploadLut65(targetLut) else false
        }

        GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
        GLES30.glUseProgram(program)

        val locPos = GLES30.glGetAttribLocation(program, "aPosition")
        val locTex = GLES30.glGetAttribLocation(program, "aTexCoord")
        quadBuffer.position(0)
        GLES30.glEnableVertexAttribArray(locPos)
        GLES30.glVertexAttribPointer(locPos, 2, GLES30.GL_FLOAT, false, 16, quadBuffer)
        quadBuffer.position(2)
        GLES30.glEnableVertexAttribArray(locTex)
        GLES30.glVertexAttribPointer(locTex, 2, GLES30.GL_FLOAT, false, 16, quadBuffer)

        GLES30.glUniformMatrix4fv(GLES30.glGetUniformLocation(program, "uSTMatrix"), 1, false, stMatrix, 0)

        GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
        GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, oesTextureId)
        GLES30.glUniform1i(GLES30.glGetUniformLocation(program, "uCameraTex"), 0)

        GLES30.glActiveTexture(GLES30.GL_TEXTURE1)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, lutTextureId)
        GLES30.glUniform1i(GLES30.glGetUniformLocation(program, "uLutTex"), 1)

        val optics = desiredOptics
        GLES30.glUniform1i(GLES30.glGetUniformLocation(program, "uHasLut"), if (hasValidLut) 1 else 0)
        GLES30.glUniform1f(GLES30.glGetUniformLocation(program, "uLutIntensity"), optics.lutIntensity)
        GLES30.glUniform1f(GLES30.glGetUniformLocation(program, "uWarmth"), optics.warmthShift)
        GLES30.glUniform1f(GLES30.glGetUniformLocation(program, "uHalation"), if (hasValidLut) optics.halationAmount else 0f)
        GLES30.glUniform1f(GLES30.glGetUniformLocation(program, "uVignette"), if (hasValidLut) optics.vignetteAmount else 0f)

        GLES30.glDrawArrays(GLES30.GL_TRIANGLE_STRIP, 0, 4)
        GLES30.glDisableVertexAttribArray(locPos)
        GLES30.glDisableVertexAttribArray(locTex)
    }

    private fun uploadLut65(lutId: String): Boolean {
        return try {
            val bytes = context.assets.open("luts/$lutId.gslut65").use { it.readBytes() }
            val expected = 65 * 65 * 65 * 4
            if (bytes.size < expected) return false
            val buf = ByteBuffer.allocateDirect(expected).order(ByteOrder.nativeOrder())
            buf.put(bytes, 0, expected)
            buf.position(0)
            GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, lutTextureId)
            GLES30.glTexImage3D(
                GLES30.GL_TEXTURE_3D,
                0,
                GLES30.GL_RGBA8,
                65, 65, 65,
                0,
                GLES30.GL_RGBA,
                GLES30.GL_UNSIGNED_BYTE,
                buf
            )
            true
        } catch (e: Exception) {
            Log.w("GSGL3DLUT", "LUT load skipped for $lutId: ${e.message}")
            false
        }
    }

    private fun buildProgram(vs: String, fs: String): Int {
        val v = compileShader(GLES30.GL_VERTEX_SHADER, vs)
        val f = compileShader(GLES30.GL_FRAGMENT_SHADER, fs)
        val p = GLES30.glCreateProgram()
        GLES30.glAttachShader(p, v)
        GLES30.glAttachShader(p, f)
        GLES30.glLinkProgram(p)
        return p
    }

    private fun compileShader(type: Int, src: String): Int {
        val id = GLES30.glCreateShader(type)
        GLES30.glShaderSource(id, src)
        GLES30.glCompileShader(id)
        return id
    }

    companion object {
        private const val VERTEX_SHADER = """#version 300 es
            in vec2 aPosition;
            in vec2 aTexCoord;
            uniform mat4 uSTMatrix;
            out vec2 vTexCoord;
            out vec2 vScreenUV;
            void main() {
                gl_Position = vec4(aPosition, 0.0, 1.0);
                vScreenUV = aTexCoord;
                vec4 transformed = uSTMatrix * vec4(aTexCoord, 0.0, 1.0);
                vTexCoord = transformed.xy;
            }
        """

        private const val FRAGMENT_SHADER = """#version 300 es
            #extension GL_OES_EGL_image_external_essl3 : require
            precision highp float;
            precision highp sampler3D;
            in vec2 vTexCoord;
            in vec2 vScreenUV;
            uniform samplerExternalOES uCameraTex;
            uniform sampler3D uLutTex;
            uniform int uHasLut;
            uniform float uLutIntensity;
            uniform float uWarmth;
            uniform float uHalation;
            uniform float uVignette;
            out vec4 fragColor;
            void main() {
                vec3 rgb = texture(uCameraTex, vTexCoord).rgb;
                if (uHasLut != 0) {
                    vec3 lutCoord = (clamp(rgb, 0.0, 1.0) * 64.0 + 0.5) / 65.0;
                    vec3 graded = texture(uLutTex, lutCoord).rgb;
                    rgb = mix(rgb, graded, clamp(uLutIntensity, 0.0, 1.0));
                }
                if (abs(uWarmth) > 0.02) {
                    float w = uWarmth * 0.13;
                    rgb.r *= (1.0 + w);
                    rgb.g *= (1.0 + w * 0.24);
                    rgb.b *= (1.0 - w * 1.18);
                }
                if (uHalation > 0.03) {
                    float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
                    float hi = smoothstep(0.76, 1.0, lum) * clamp(uHalation * 0.26, 0.0, 0.28);
                    rgb += vec3(hi, hi * 0.34, hi * 0.10);
                }
                if (uVignette > 0.02) {
                    vec2 d = (vScreenUV - 0.5) * vec2(1.0, 1.15);
                    float vig = 1.0 - smoothstep(0.18, 0.92, dot(d, d)) * clamp(uVignette * 0.65, 0.0, 0.75);
                    rgb *= vig;
                }
                fragColor = vec4(clamp(rgb, 0.0, 1.0), 1.0);
            }
        """
    }
}
