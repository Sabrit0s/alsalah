package com.ahmedsabry.alsalah

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer

/**
 * فيديو للآية: صورة الكارت ثابتة، وصوت الشيخ (ملفات الآيات ورا بعض).
 * كله على الموبايل بـ MediaCodec، من غير مكتبات ولا إنترنت.
 */
object AyahVideoMaker {
    private const val FPS = 1
    private const val TIMEOUT = 10_000L

    private class Sample(val data: ByteArray, val ptsUs: Long, val flags: Int)

    fun make(imagePath: String, audioPaths: List<String>, outPath: String) {
        val (pcm, rate, channels) = decodeAll(audioPaths)
        val durationUs = pcm.size / 2 / channels * 1_000_000L / rate
        require(durationUs > 0) { "no audio" }
        val (aFormat, aSamples) = encodeAudio(pcm, rate, channels)
        val bmp = BitmapFactory.decodeFile(imagePath) ?: error("bad image")
        val (vFormat, vSamples) = encodeVideo(bmp, durationUs)
        bmp.recycle()

        val out = File(outPath)
        out.parentFile?.mkdirs()
        if (out.exists()) out.delete()
        val muxer = MediaMuxer(outPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
            val v = muxer.addTrack(vFormat)
            val a = muxer.addTrack(aFormat)
            muxer.start()
            val info = MediaCodec.BufferInfo()
            for ((track, list) in listOf(v to vSamples, a to aSamples)) {
                for (s in list) {
                    info.set(0, s.data.size, s.ptsUs, s.flags)
                    muxer.writeSampleData(track, ByteBuffer.wrap(s.data), info)
                }
            }
            muxer.stop()
        } finally {
            muxer.release()
        }
    }

    /** بيفك ملفات MP3 لـ PCM 16 بت. كلهم لازم يبقوا بنفس التردد وعدد القنوات. */
    private fun decodeAll(paths: List<String>): Triple<ByteArray, Int, Int> {
        val out = ByteArrayOutputStream()
        var rate = 0
        var channels = 0
        for (p in paths) {
            val ex = MediaExtractor()
            ex.setDataSource(p)
            val track = (0 until ex.trackCount).first {
                ex.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            }
            ex.selectTrack(track)
            val fmt = ex.getTrackFormat(track)
            val codec = MediaCodec.createDecoderByType(fmt.getString(MediaFormat.KEY_MIME)!!)
            codec.configure(fmt, null, null, 0)
            codec.start()
            val info = MediaCodec.BufferInfo()
            var inDone = false
            var outDone = false
            while (!outDone) {
                if (!inDone) {
                    val i = codec.dequeueInputBuffer(TIMEOUT)
                    if (i >= 0) {
                        val buf = codec.getInputBuffer(i)!!
                        val n = ex.readSampleData(buf, 0)
                        if (n < 0) {
                            codec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inDone = true
                        } else {
                            codec.queueInputBuffer(i, 0, n, ex.sampleTime, 0)
                            ex.advance()
                        }
                    }
                }
                val o = codec.dequeueOutputBuffer(info, TIMEOUT)
                if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    val f = codec.outputFormat
                    val r = f.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    val c = f.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    if (rate == 0) {
                        rate = r
                        channels = c
                    } else require(r == rate && c == channels) { "mixed audio formats" }
                } else if (o >= 0) {
                    if (info.size > 0) {
                        val buf = codec.getOutputBuffer(o)!!
                        val bytes = ByteArray(info.size)
                        buf.position(info.offset)
                        buf.get(bytes)
                        out.write(bytes)
                    }
                    codec.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outDone = true
                }
            }
            codec.stop()
            codec.release()
            ex.release()
        }
        require(rate > 0) { "no audio decoded" }
        return Triple(out.toByteArray(), rate, channels)
    }

    private class Out {
        var format: MediaFormat? = null
        var eos = false
    }

    /** بياخد كل اللي طلع من الـ encoder لحد دلوقتي. */
    private fun drain(
        codec: MediaCodec,
        samples: MutableList<Sample>,
        info: MediaCodec.BufferInfo,
        out: Out,
        timeout: Long,
    ) {
        while (!out.eos) {
            val o = codec.dequeueOutputBuffer(info, timeout)
            when {
                o == MediaCodec.INFO_TRY_AGAIN_LATER -> return
                o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> out.format = codec.outputFormat
                o >= 0 -> {
                    val isConfig = info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                    if (info.size > 0 && !isConfig) {
                        val buf = codec.getOutputBuffer(o)!!
                        val bytes = ByteArray(info.size)
                        buf.position(info.offset)
                        buf.get(bytes)
                        val key = info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME
                        samples.add(Sample(bytes, info.presentationTimeUs, key))
                    }
                    codec.releaseOutputBuffer(o, false)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) out.eos = true
                }
            }
        }
    }

    private fun encodeAudio(pcm: ByteArray, rate: Int, channels: Int): Pair<MediaFormat, List<Sample>> {
        val fmt = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, rate, channels)
        fmt.setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
        fmt.setInteger(MediaFormat.KEY_BIT_RATE, 96_000)
        fmt.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16_384)
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        codec.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()
        val samples = mutableListOf<Sample>()
        val info = MediaCodec.BufferInfo()
        val out = Out()
        var pos = 0
        val bytesPerSec = rate * channels * 2L
        var eos = false
        while (!eos) {
            val i = codec.dequeueInputBuffer(TIMEOUT)
            if (i >= 0) {
                val buf = codec.getInputBuffer(i)!!
                buf.clear()
                val n = minOf(buf.capacity(), pcm.size - pos) / (2 * channels) * (2 * channels)
                val pts = pos * 1_000_000L / bytesPerSec
                if (n <= 0) {
                    codec.queueInputBuffer(i, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                    eos = true
                } else {
                    buf.put(pcm, pos, n)
                    codec.queueInputBuffer(i, 0, n, pts, 0)
                    pos += n
                }
            }
            drain(codec, samples, info, out, 0)
        }
        while (!out.eos) drain(codec, samples, info, out, TIMEOUT)
        codec.stop()
        codec.release()
        return (out.format ?: error("no audio format")) to samples
    }

    private fun encodeVideo(src: Bitmap, durationUs: Long): Pair<MediaFormat, List<Sample>> {
        // مقاس زوجي ومش أكبر من 1080 عشان كل الموبايلات تعرف تعمله.
        val scale = minOf(1f, 1080f / maxOf(src.width, src.height))
        val w = ((src.width * scale).toInt() / 16) * 16
        val h = ((src.height * scale).toInt() / 16) * 16
        val bmp = Bitmap.createScaledBitmap(src, w, h, true)
        val fmt = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, w, h)
        fmt.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
        fmt.setInteger(MediaFormat.KEY_BIT_RATE, 1_500_000)
        fmt.setInteger(MediaFormat.KEY_FRAME_RATE, FPS)
        fmt.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        codec.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()

        // ألوان الصورة بنظام YUV مرة واحدة.
        val argb = IntArray(w * h)
        bmp.getPixels(argb, 0, w, 0, 0, w, h)
        if (bmp != src) bmp.recycle()
        val yP = ByteArray(w * h)
        val uP = ByteArray(w * h / 4)
        val vP = ByteArray(w * h / 4)
        for (j in 0 until h) for (i in 0 until w) {
            val c = argb[j * w + i]
            val r = (c shr 16) and 0xff
            val g = (c shr 8) and 0xff
            val b = c and 0xff
            yP[j * w + i] = (((66 * r + 129 * g + 25 * b + 128) shr 8) + 16).coerceIn(0, 255).toByte()
            if (j % 2 == 0 && i % 2 == 0) {
                val k = (j / 2) * (w / 2) + i / 2
                uP[k] = (((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128).coerceIn(0, 255).toByte()
                vP[k] = (((112 * r - 94 * g - 18 * b + 128) shr 8) + 128).coerceIn(0, 255).toByte()
            }
        }

        val frames = (durationUs * FPS / 1_000_000L).toInt() + 1
        val samples = mutableListOf<Sample>()
        val info = MediaCodec.BufferInfo()
        val out = Out()
        var n = 0
        while (n <= frames) {
            val i = codec.dequeueInputBuffer(TIMEOUT)
            if (i >= 0) {
                val pts = n * 1_000_000L / FPS
                if (n == frames) {
                    codec.queueInputBuffer(i, 0, 0, pts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                } else {
                    val img = codec.getInputImage(i)!!
                    val planes = img.planes
                    fun put(plane: android.media.Image.Plane, data: ByteArray, pw: Int, ph: Int) {
                        val buf = plane.buffer
                        val rs = plane.rowStride
                        val ps = plane.pixelStride
                        for (y in 0 until ph) {
                            if (ps == 1) {
                                buf.position(y * rs)
                                buf.put(data, y * pw, pw)
                            } else {
                                for (x in 0 until pw) buf.put(y * rs + x * ps, data[y * pw + x])
                            }
                        }
                    }
                    put(planes[0], yP, w, h)
                    put(planes[1], uP, w / 2, h / 2)
                    put(planes[2], vP, w / 2, h / 2)
                    codec.queueInputBuffer(i, 0, w * h * 3 / 2, pts, 0)
                }
                n++
            }
            drain(codec, samples, info, out, 0)
        }
        while (!out.eos) drain(codec, samples, info, out, TIMEOUT)
        codec.stop()
        codec.release()
        return (out.format ?: error("no video format")) to samples
    }
}
