// MetalFX spatial upscaling of the window picture (see metalfx.h). Compiled with ARC (iOS only).

#include "metalfx.h"

#include <plume_vulkan.h>
#include <rex/logging.h>

#import <Metal/Metal.h>
#import <MetalFX/MetalFX.h>

namespace gtav::native {

MetalFxUpscaler::~MetalFxUpscaler() {
  if (scaler_) CFRelease(scaler_);
  if (queue_) CFRelease(queue_);
}

bool MetalFxUpscaler::Create(plume::RenderDevice* device, plume::RenderCommandQueue* queue, plume::RenderTexture* input,
                             plume::RenderTexture* output, uint32_t input_width, uint32_t input_height,
                             uint32_t output_width, uint32_t output_height) {
  if (!vkExportMetalObjectsEXT) {
    REXLOG_WARN("[native] MetalFX: off, MoltenVK does not export Metal objects (VK_EXT_metal_objects)");
    return false;
  }
  VkExportMetalDeviceInfoEXT device_info = {VK_STRUCTURE_TYPE_EXPORT_METAL_DEVICE_INFO_EXT};
  VkExportMetalCommandQueueInfoEXT queue_info = {VK_STRUCTURE_TYPE_EXPORT_METAL_COMMAND_QUEUE_INFO_EXT, &device_info};
  queue_info.queue = static_cast<plume::VulkanCommandQueue*>(queue)->queue->vk;
  VkExportMetalTextureInfoEXT input_info = {VK_STRUCTURE_TYPE_EXPORT_METAL_TEXTURE_INFO_EXT, &queue_info};
  input_info.image = static_cast<plume::VulkanTexture*>(input)->vk;
  input_info.plane = VK_IMAGE_ASPECT_PLANE_0_BIT;
  VkExportMetalTextureInfoEXT output_info = {VK_STRUCTURE_TYPE_EXPORT_METAL_TEXTURE_INFO_EXT, &input_info};
  output_info.image = static_cast<plume::VulkanTexture*>(output)->vk;
  output_info.plane = VK_IMAGE_ASPECT_PLANE_0_BIT;
  VkExportMetalObjectsInfoEXT objects = {VK_STRUCTURE_TYPE_EXPORT_METAL_OBJECTS_INFO_EXT, &output_info};
  vkExportMetalObjectsEXT(static_cast<plume::VulkanDevice*>(device)->vk, &objects);
  id<MTLDevice> mtl_device = device_info.mtlDevice;
  id<MTLTexture> color = input_info.mtlTexture;
  id<MTLTexture> upscaled = output_info.mtlTexture;
  if (!mtl_device || !queue_info.mtlCommandQueue || !color || !upscaled) {
    REXLOG_WARN("[native] MetalFX: off, MoltenVK exported no device, queue or textures");
    return false;
  }
  if (![MTLFXSpatialScalerDescriptor supportsDevice:mtl_device]) {
    REXLOG_WARN("[native] MetalFX: off, {} has no spatial scaler", mtl_device.name.UTF8String);
    return false;
  }
  MTLFXSpatialScalerDescriptor* descriptor = [MTLFXSpatialScalerDescriptor new];
  descriptor.inputWidth = input_width;
  descriptor.inputHeight = input_height;
  descriptor.outputWidth = output_width;
  descriptor.outputHeight = output_height;
  descriptor.colorTextureFormat = color.pixelFormat;
  descriptor.outputTextureFormat = upscaled.pixelFormat;
  // The picture is the game's final 8-bit, gamma-encoded frame.
  descriptor.colorProcessingMode = MTLFXSpatialScalerColorProcessingModePerceptual;
  id<MTLFXSpatialScaler> scaler = [descriptor newSpatialScalerWithDevice:mtl_device];
  if (!scaler) {
    REXLOG_WARN("[native] MetalFX: off, no spatial scaler for {}x{} -> {}x{}", input_width, input_height, output_width,
                output_height);
    return false;
  }
  if ((color.usage & scaler.colorTextureUsage) != scaler.colorTextureUsage ||
      (upscaled.usage & scaler.outputTextureUsage) != scaler.outputTextureUsage) {
    REXLOG_WARN("[native] MetalFX: off, texture usage: input {:X} (needs {:X}), output {:X} (needs {:X})",
                uint64_t(color.usage), uint64_t(scaler.colorTextureUsage), uint64_t(upscaled.usage),
                uint64_t(scaler.outputTextureUsage));
    return false;
  }
  scaler.colorTexture = color;
  scaler.outputTexture = upscaled;
  scaler.inputContentWidth = input_width;
  scaler.inputContentHeight = input_height;
  queue_ = (__bridge_retained void*)queue_info.mtlCommandQueue;
  scaler_ = (__bridge_retained void*)scaler;
  REXLOG_INFO("[native] MetalFX spatial upscaling {}x{} -> {}x{} on {}", input_width, input_height, output_width,
              output_height, mtl_device.name.UTF8String);
  return true;
}

void MetalFxUpscaler::Encode() {
  @autoreleasepool {
    id<MTLCommandBuffer> commands = [(__bridge id<MTLCommandQueue>)queue_ commandBuffer];
    commands.label = @"MetalFX upscale";
    [(__bridge id<MTLFXSpatialScaler>)scaler_ encodeToCommandBuffer:commands];
    [commands commit];
  }
}

}  // namespace gtav::native
