package com.example.ai_tools

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.net.Uri
import java.io.File
import java.nio.ByteBuffer

object VideoClip {
    fun export(
        context: Context,
        uri: Uri,
        file: File,
        startSeconds: Double,
        endSeconds: Double?,
        includeAudio: Boolean,
    ) {
        require(startSeconds.isFinite() && startSeconds >= 0) { "O início do corte é inválido." }
        require(endSeconds == null || endSeconds.isFinite() && endSeconds > startSeconds) {
            "O fim do corte deve ser posterior ao início."
        }
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(context, uri, null)
            val muxer = MediaMuxer(file.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            try {
                val tracks = mutableMapOf<Int, Int>()
                val videoTracks = mutableSetOf<Int>()
                var hasVideo = false
                var durationUs = 0L
                for (index in 0 until extractor.trackCount) {
                    val format = extractor.getTrackFormat(index)
                    val mime = format.getString(MediaFormat.KEY_MIME).orEmpty()
                    if (format.containsKey(MediaFormat.KEY_DURATION)) {
                        durationUs = maxOf(durationUs, format.getLong(MediaFormat.KEY_DURATION))
                    }
                    if (!mime.startsWith("audio/") && !mime.startsWith("video/")) continue
                    if (!includeAudio && mime.startsWith("audio/")) continue
                    tracks[index] = muxer.addTrack(format)
                    extractor.selectTrack(index)
                    if (mime.startsWith("video/")) {
                        hasVideo = true
                        videoTracks.add(index)
                        if (format.containsKey(MediaFormat.KEY_ROTATION)) {
                            muxer.setOrientationHint(format.getInteger(MediaFormat.KEY_ROTATION))
                        }
                    }
                }
                require(hasVideo) { "O arquivo não contém uma faixa de vídeo compatível." }
                val requestedStartUs = (startSeconds * 1_000_000).toLong()
                require(durationUs == 0L || requestedStartUs < durationUs) {
                    "O início do corte está fora da duração do vídeo."
                }
                if (requestedStartUs > 0) {
                    extractor.seekTo(requestedStartUs, MediaExtractor.SEEK_TO_NEXT_SYNC)
                }
                require(extractor.sampleTrackIndex >= 0 && extractor.sampleTime >= 0) {
                    "Não há quadros de vídeo no trecho selecionado."
                }
                val effectiveStartUs = extractor.sampleTime.coerceAtLeast(0)
                muxer.start()
                var buffer = ByteBuffer.allocate(1024 * 1024)
                val info = MediaCodec.BufferInfo()
                var wroteVideoSample = false
                val endUs = endSeconds?.let { (it * 1_000_000).toLong() }
                while (extractor.sampleTrackIndex >= 0 &&
                    (endUs == null || extractor.sampleTime < endUs)) {
                    val track = tracks.getValue(extractor.sampleTrackIndex)
                    val sampleSize = extractor.sampleSize
                    require(sampleSize in 0..Int.MAX_VALUE.toLong()) { "Amostra de vídeo inválida." }
                    if (sampleSize > buffer.capacity()) buffer = ByteBuffer.allocate(sampleSize.toInt())
                    buffer.clear()
                    val size = extractor.readSampleData(buffer, 0)
                    if (size < 0) break
                    val relativeTimeUs = extractor.sampleTime - effectiveStartUs
                    if (relativeTimeUs < 0) {
                        if (!extractor.advance()) break
                        continue
                    }
                    val flags = if (extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0) {
                        MediaCodec.BUFFER_FLAG_KEY_FRAME
                    } else 0
                    info.set(0, size, relativeTimeUs, flags)
                    muxer.writeSampleData(track, buffer, info)
                    if (extractor.sampleTrackIndex in videoTracks) wroteVideoSample = true
                    if (!extractor.advance()) break
                }
                require(wroteVideoSample) { "O intervalo escolhido não contém quadros de vídeo." }
                muxer.stop()
            } finally {
                muxer.release()
            }
        } finally {
            extractor.release()
        }
    }
}

