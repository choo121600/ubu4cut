#include "gst_player.h"

#include <gst/video/video.h>

#define GstPlayer_GstInit_ProgramName   "gstreamer"
#define GstPlayer_GstInit_Arg1          "/home/1.ogg"

GstPlayer::GstPlayer(const std::vector<std::string>& cmd_arguments) {
  // Initialize GStreamer without command-line option parsing.
  // The previous code passed a malformed argv (a stack array cast to
  // char***), which made gst_init crash inside g_option_context_parse.
  // Passing NULL/NULL is explicitly supported and skips option parsing.
  (void)cmd_arguments;
  gst_init(nullptr, nullptr);
}

GstPlayer::~GstPlayer() {
  // Tear the pipeline down here so destroying a player (Dispose on page exit)
  // STOPS the GStreamer streaming thread before this object and its FrameData
  // are freed. Without it the pipeline kept PLAYING after the player was freed,
  // and newSample() ran against a dangling `this`/sink_ — the "GST_IS_APP_SINK
  // assertion failed" spam followed by SIGSEGV. The old texture-path concern
  // that led to commenting this out no longer applies: frames now travel over a
  // method channel + RawImage, not the FlPixelBufferTexture path.
  freeGst();
}

void GstPlayer::onVideo(VideoFrameCallback callback) {
  video_callback_ = callback;
}

void GstPlayer::play(const gchar* pipelineString) {
  pipelineString_ = pipelineString;

  // Check and free previous playing GStreamers if any
  if (sink_ != nullptr || pipeline != nullptr) {
    freeGst();
  }

  GError* error = nullptr;
  pipeline = gst_parse_launch(
       pipelineString_.c_str(),
      &error);

  if (error != nullptr) {
    g_print("GStreamer pipeline error: %s\n", error->message);
    g_error_free(error);
    return;
  }

  if (pipeline == nullptr) {
    g_print("Failed to create GStreamer pipeline\n");
    return;
  }

  sink_ = gst_bin_get_by_name(GST_BIN(pipeline), "sink");
  if (sink_ == nullptr) {
    g_print("Failed to find sink element in pipeline\n");
    gst_object_unref(pipeline);
    pipeline = nullptr;
    return;
  }

  gst_app_sink_set_emit_signals(GST_APP_SINK(sink_), TRUE);
  g_signal_connect(sink_, "new-sample", G_CALLBACK(newSample), (gpointer)this);

  GstStateChangeReturn ret = gst_element_set_state(pipeline, GST_STATE_PLAYING);
  if (ret == GST_STATE_CHANGE_FAILURE) {
    g_print("Failed to set pipeline to PLAYING state\n");
    freeGst();
  }
}

void GstPlayer::freeGst(void) {
  // Stop new-sample callbacks BEFORE tearing the sink down, so the streaming
  // thread cannot run newSample() against a half-freed sink. That race crashed
  // the app with a "GST_IS_APP_SINK assertion failed" spam followed by SIGSEGV
  // whenever the pipeline was disposed (e.g. leaving the page or rebuilding the
  // preview widget).
  if (sink_ != nullptr) {
    gst_app_sink_set_emit_signals(GST_APP_SINK(sink_), FALSE);
    g_signal_handlers_disconnect_by_data(sink_, this);
  }
  if (pipeline != nullptr) {
    gst_element_set_state(pipeline, GST_STATE_NULL);
    // Block until the NULL transition actually completes. For a live source the
    // state change can be async, so without this wait we could unref while the
    // streaming thread is still winding down inside newSample() → use-after-free.
    // Waiting joins that thread first.
    gst_element_get_state(pipeline, nullptr, nullptr, GST_CLOCK_TIME_NONE);
    gst_object_unref(pipeline);
    pipeline = nullptr;
  }
  if (sink_ != nullptr) {
    gst_object_unref(sink_);
    sink_ = nullptr;
  }
}

GstFlowReturn GstPlayer::newSample(GstAppSink *sink, gpointer gSelf) {
  GstPlayer* self = static_cast<GstPlayer*>(gSelf);
  // Pull from the appsink handed to the callback, not self->sink_: during
  // teardown self->sink_ can be cleared on another thread, and a stale pointer
  // trips the GST_IS_APP_SINK assertion.
  GstSample* sample = gst_app_sink_pull_sample(sink);
  if (sample == NULL) {
    return GST_FLOW_OK;
  }

  GstCaps* sampleCaps = gst_sample_get_caps(sample);
  GstBuffer* buffer_ = gst_sample_get_buffer(sample);
  GstVideoInfo video_info;
  gst_video_info_init(&video_info);

  if (sampleCaps != NULL && buffer_ != NULL &&
      gst_video_info_from_caps(&video_info, sampleCaps)) {
    GstMapInfo bufferInfo;
    if (gst_buffer_map(buffer_, &bufferInfo, GST_MAP_READ)) {
      self->video_callback_(
          bufferInfo.data,
          (uint32_t)bufferInfo.size,
          video_info.width,
          video_info.height,
          video_info.stride[0]);
      gst_buffer_unmap(buffer_, &bufferInfo);
    }
  }

  gst_sample_unref(sample);

  return GST_FLOW_OK;
}

GstPlayer* GstPlayers::Get(int32_t id, std::vector<std::string> cmd_arguments) {
  std::lock_guard<std::mutex> lock(mutex_);
  auto [it, added] = players_.try_emplace(id, nullptr);
  if (added) {
    it->second = std::make_unique<GstPlayer>(cmd_arguments);
  }
  return it->second.get();
}

void GstPlayers::Dispose(int32_t id) {
  std::lock_guard<std::mutex> lock(mutex_);
  players_.erase(id);
}
