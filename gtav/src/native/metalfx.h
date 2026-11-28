#pragma once
// MetalFX spatial upscaling of the window picture (iOS; renderer.cpp --gtav_native_upscale).
// MoltenVK hands out the Metal objects behind plume's Vulkan queue and textures
// (VK_EXT_metal_objects). The scaler's command buffer is committed on that queue after the frame's
// submission and before the present's, and Metal runs it there: MoltenVK submits synchronously on
// the calling thread, and its textures are hazard-tracked.

#include <plume_render_interface.h>

#include <cstdint>

namespace gtav::native {

class MetalFxUpscaler {
 public:
  ~MetalFxUpscaler();
  // input (RGBA8, render size) -> output (RGBA8 storage image, picture size). False (logged) when
  // MoltenVK, the device or MetalFX can't do it: the renderer then keeps its plain blit.
  bool Create(plume::RenderDevice* device, plume::RenderCommandQueue* queue, plume::RenderTexture* input,
              plume::RenderTexture* output, uint32_t input_width, uint32_t input_height, uint32_t output_width,
              uint32_t output_height);
  // One Metal command buffer, input -> output. On the queue's submit thread, after the frame's submission.
  void Encode();

 private:
  void* queue_ = nullptr;   // id<MTLCommandQueue>, retained
  void* scaler_ = nullptr;  // id<MTLFXSpatialScaler>, retained
};

}  // namespace gtav::native
