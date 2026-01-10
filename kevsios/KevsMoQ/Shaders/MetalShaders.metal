//
//  MetalShaders.metal
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  Metal compute shaders for video frame processing
//

#include <metal_stdlib>
using namespace metal;

// Shader parameters buffer
struct ShaderParams {
    float intensity;
    float blurRadius;
    float aberrationStrength;
    float vignetteStrength;
    float sharpenAmount;
    float padding[3];
};

// Luminance weights (ITU-R BT.601 - standard for video)
constant float3 LUMINANCE_WEIGHTS = float3(0.299, 0.587, 0.114);

// ============================================================================
// PASSTHROUGH SHADER - No effect, just copy
// ============================================================================
kernel void passthrough_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    if (gid.x >= input.get_width() || gid.y >= input.get_height()) {
        return;
    }

    float4 color = input.read(gid);
    output.write(color, gid);
}

// ============================================================================
// GRAYSCALE SHADER - Convert to grayscale
// ============================================================================
kernel void grayscale_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    if (gid.x >= input.get_width() || gid.y >= input.get_height()) {
        return;
    }

    float4 color = input.read(gid);
    float gray = dot(color.rgb, LUMINANCE_WEIGHTS);

    // Mix between original and grayscale based on intensity
    float3 result = mix(color.rgb, float3(gray), params.intensity);
    output.write(float4(result, color.a), gid);
}

// ============================================================================
// SEPIA SHADER - Sepia tone effect
// ============================================================================
kernel void sepia_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    if (gid.x >= input.get_width() || gid.y >= input.get_height()) {
        return;
    }

    float4 color = input.read(gid);

    // Sepia matrix
    float3 sepia;
    sepia.r = dot(color.rgb, float3(0.393, 0.769, 0.189));
    sepia.g = dot(color.rgb, float3(0.349, 0.686, 0.168));
    sepia.b = dot(color.rgb, float3(0.272, 0.534, 0.131));

    // Clamp to valid range
    sepia = clamp(sepia, 0.0, 1.0);

    // Mix between original and sepia based on intensity
    float3 result = mix(color.rgb, sepia, params.intensity);
    output.write(float4(result, color.a), gid);
}

// ============================================================================
// EDGE DETECTION SHADER - Sobel operator
// ============================================================================
kernel void sobel_edge_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    uint width = input.get_width();
    uint height = input.get_height();

    if (gid.x >= width || gid.y >= height) {
        return;
    }

    // Handle edges
    if (gid.x == 0 || gid.y == 0 || gid.x >= width - 1 || gid.y >= height - 1) {
        output.write(float4(0, 0, 0, 1), gid);
        return;
    }

    // Sample 3x3 neighborhood
    float samples[9];
    int idx = 0;
    for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
            float4 sample = input.read(uint2(gid.x + i, gid.y + j));
            samples[idx++] = dot(sample.rgb, LUMINANCE_WEIGHTS);
        }
    }

    // Sobel kernels
    // Gx: -1 0 1    Gy: -1 -2 -1
    //     -2 0 2         0  0  0
    //     -1 0 1         1  2  1

    float gx = samples[2] - samples[0] + 2.0 * (samples[5] - samples[3]) + samples[8] - samples[6];
    float gy = samples[6] - samples[0] + 2.0 * (samples[7] - samples[1]) + samples[8] - samples[2];

    float edge = sqrt(gx * gx + gy * gy);
    edge = clamp(edge * params.intensity, 0.0, 1.0);

    output.write(float4(edge, edge, edge, 1.0), gid);
}

// ============================================================================
// GAUSSIAN BLUR SHADER - 9x9 Gaussian blur for more visible effect
// ============================================================================
kernel void gaussian_blur_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    uint width = input.get_width();
    uint height = input.get_height();

    if (gid.x >= width || gid.y >= height) {
        return;
    }

    // Use larger blur radius based on intensity
    // At full intensity (1.0), use radius of 8 pixels
    // At half intensity (0.5), use radius of 4 pixels
    int blurRadius = int(max(1.0, 8.0 * params.intensity));

    float4 sum = float4(0.0);
    float weightSum = 0.0;

    // Simple box blur that's easy to see
    // We'll make it gaussian-ish by using distance-based weights
    for (int j = -blurRadius; j <= blurRadius; j++) {
        for (int i = -blurRadius; i <= blurRadius; i++) {
            int2 samplePos = int2(gid) + int2(i, j);
            samplePos = clamp(samplePos, int2(0), int2(width - 1, height - 1));

            // Calculate gaussian-like weight based on distance
            float distance = sqrt(float(i * i + j * j));
            float sigma = float(blurRadius) / 2.0;
            float weight = exp(-(distance * distance) / (2.0 * sigma * sigma));

            float4 sample = input.read(uint2(samplePos));
            sum += sample * weight;
            weightSum += weight;
        }
    }

    // Normalize
    float4 blurred = sum / weightSum;

    // Mix between original and blurred based on intensity
    float4 original = input.read(gid);
    float4 result = mix(original, blurred, params.intensity);
    output.write(result, gid);
}

// ============================================================================
// CHROMATIC ABERRATION SHADER - RGB channel separation
// ============================================================================
kernel void chromatic_aberration_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    uint width = input.get_width();
    uint height = input.get_height();

    if (gid.x >= width || gid.y >= height) {
        return;
    }

    float2 center = float2(width, height) * 0.5;
    float2 pos = float2(gid);
    float2 dir = pos - center;
    float dist = length(dir) / length(center);

    // Normalize direction
    dir = normalize(dir);

    // Calculate offsets based on distance from center
    float strength = params.aberrationStrength * dist * params.intensity;
    float2 offsetR = dir * strength * 2.0;
    float2 offsetB = dir * strength * -2.0;

    // Sample channels with offset
    int2 posR = clamp(int2(pos + offsetR), int2(0), int2(width - 1, height - 1));
    int2 posB = clamp(int2(pos + offsetB), int2(0), int2(width - 1, height - 1));

    float r = input.read(uint2(posR)).r;
    float g = input.read(gid).g;
    float b = input.read(uint2(posB)).b;

    output.write(float4(r, g, b, 1.0), gid);
}

// ============================================================================
// VIGNETTE SHADER - Dark corners effect
// ============================================================================
kernel void vignette_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    uint width = input.get_width();
    uint height = input.get_height();

    if (gid.x >= width || gid.y >= height) {
        return;
    }

    float4 color = input.read(gid);

    // Calculate normalized coordinates (-1 to 1)
    float2 uv = float2(gid) / float2(width, height) * 2.0 - 1.0;

    // Calculate vignette factor
    float dist = length(uv);
    float vignette = 1.0 - smoothstep(0.5, 1.5, dist * params.vignetteStrength * params.intensity);

    output.write(float4(color.rgb * vignette, color.a), gid);
}

// ============================================================================
// INVERT SHADER - Invert colors
// ============================================================================
kernel void invert_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    if (gid.x >= input.get_width() || gid.y >= input.get_height()) {
        return;
    }

    float4 color = input.read(gid);
    float3 inverted = 1.0 - color.rgb;

    // Mix between original and inverted based on intensity
    float3 result = mix(color.rgb, inverted, params.intensity);
    output.write(float4(result, color.a), gid);
}

// ============================================================================
// SHARPEN SHADER - Unsharp mask
// ============================================================================
kernel void sharpen_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    uint width = input.get_width();
    uint height = input.get_height();

    if (gid.x >= width || gid.y >= height) {
        return;
    }

    // Handle edges
    if (gid.x == 0 || gid.y == 0 || gid.x >= width - 1 || gid.y >= height - 1) {
        output.write(input.read(gid), gid);
        return;
    }

    // Sharpen kernel:
    //  0 -1  0
    // -1  5 -1
    //  0 -1  0

    float4 center = input.read(gid);
    float4 up = input.read(uint2(gid.x, gid.y - 1));
    float4 down = input.read(uint2(gid.x, gid.y + 1));
    float4 left = input.read(uint2(gid.x - 1, gid.y));
    float4 right = input.read(uint2(gid.x + 1, gid.y));

    float4 sharpened = center * (1.0 + 4.0 * params.sharpenAmount * params.intensity)
                     - (up + down + left + right) * params.sharpenAmount * params.intensity;

    sharpened = clamp(sharpened, 0.0, 1.0);
    output.write(sharpened, gid);
}

// ============================================================================
// EMBOSS SHADER - Emboss effect
// ============================================================================
kernel void emboss_kernel(
    texture2d<float, access::read> input [[texture(0)]],
    texture2d<float, access::write> output [[texture(1)]],
    constant ShaderParams& params [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    uint width = input.get_width();
    uint height = input.get_height();

    if (gid.x >= width || gid.y >= height) {
        return;
    }

    // Handle edges
    if (gid.x == 0 || gid.y == 0 || gid.x >= width - 1 || gid.y >= height - 1) {
        output.write(float4(0.5, 0.5, 0.5, 1.0), gid);
        return;
    }

    // Emboss kernel:
    // -2 -1  0
    // -1  1  1
    //  0  1  2

    float4 tl = input.read(uint2(gid.x - 1, gid.y - 1));
    float4 t = input.read(uint2(gid.x, gid.y - 1));
    float4 l = input.read(uint2(gid.x - 1, gid.y));
    float4 c = input.read(gid);
    float4 r = input.read(uint2(gid.x + 1, gid.y));
    float4 b = input.read(uint2(gid.x, gid.y + 1));
    float4 br = input.read(uint2(gid.x + 1, gid.y + 1));

    float4 embossed = -2.0 * tl - t - l + c + r + b + 2.0 * br;
    embossed = embossed * 0.5 + 0.5; // Shift to 0-1 range

    // Mix between original and embossed based on intensity
    float4 original = input.read(gid);
    float4 result = mix(original, embossed, params.intensity);
    output.write(result, gid);
}
