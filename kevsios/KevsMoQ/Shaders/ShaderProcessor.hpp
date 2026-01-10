//
//  ShaderProcessor.hpp
//  KevsMoQ
//
//  Copyright (c) Pyrmont Brewery 2025. All rights reserved.
//  Author: Kevin Staunton-Lambert
//
//  C++20 Metal shader processor for video frame effects
//

#pragma once

#include "../Video/VideoFrame.hpp"
#include <string>
#include <string_view>
#include <memory>
#include <optional>
#include <functional>

namespace kevsmoq {

// Available shader types
enum class ShaderType {
    Passthrough,        // No effect, just copy
    Grayscale,          // Convert to grayscale
    Sepia,              // Sepia tone effect
    EdgeDetect,         // Sobel edge detection
    GaussianBlur,       // Gaussian blur
    ChromaticAberration,// RGB channel separation
    Vignette,           // Dark corners vignette
    Invert,             // Invert colors
    Sharpen,            // Sharpen edges
    Emboss              // Emboss effect
};

// Convert shader type to string
[[nodiscard]] inline auto shaderTypeName(ShaderType type) -> std::string_view {
    switch (type) {
        case ShaderType::Passthrough: return "passthrough";
        case ShaderType::Grayscale: return "grayscale";
        case ShaderType::Sepia: return "sepia";
        case ShaderType::EdgeDetect: return "edge_detect";
        case ShaderType::GaussianBlur: return "gaussian_blur";
        case ShaderType::ChromaticAberration: return "chromatic_aberration";
        case ShaderType::Vignette: return "vignette";
        case ShaderType::Invert: return "invert";
        case ShaderType::Sharpen: return "sharpen";
        case ShaderType::Emboss: return "emboss";
    }
    return "unknown";
}

// Parse shader type from string
[[nodiscard]] inline auto parseShaderType(std::string_view name) -> std::optional<ShaderType> {
    if (name == "passthrough") return ShaderType::Passthrough;
    if (name == "grayscale") return ShaderType::Grayscale;
    if (name == "sepia") return ShaderType::Sepia;
    if (name == "edge_detect" || name == "sobel") return ShaderType::EdgeDetect;
    if (name == "gaussian_blur" || name == "blur") return ShaderType::GaussianBlur;
    if (name == "chromatic_aberration" || name == "chromatic") return ShaderType::ChromaticAberration;
    if (name == "vignette") return ShaderType::Vignette;
    if (name == "invert") return ShaderType::Invert;
    if (name == "sharpen") return ShaderType::Sharpen;
    if (name == "emboss") return ShaderType::Emboss;
    return std::nullopt;
}

// Shader parameters
struct ShaderParams {
    float intensity = 1.0f;         // Effect intensity (0-1)
    float blurRadius = 5.0f;        // For Gaussian blur
    float aberrationStrength = 2.0f;// For chromatic aberration
    float vignetteStrength = 0.5f;  // For vignette
    float sharpenAmount = 1.0f;     // For sharpen
};

// Forward declaration
class ShaderProcessorImpl;

// Handle for custom shaders
using ShaderHandle = uint32_t;
constexpr ShaderHandle InvalidShaderHandle = 0;

// C++20 Metal Shader Processor
class ShaderProcessor {
public:
    ShaderProcessor();
    ~ShaderProcessor();

    // Non-copyable, movable
    ShaderProcessor(const ShaderProcessor&) = delete;
    ShaderProcessor& operator=(const ShaderProcessor&) = delete;
    ShaderProcessor(ShaderProcessor&&) noexcept;
    ShaderProcessor& operator=(ShaderProcessor&&) noexcept;

    // Initialize Metal device and pipelines
    [[nodiscard]] auto initialize() -> bool;

    // Check if initialized
    [[nodiscard]] auto isInitialized() const noexcept -> bool;

    // Set current shader type
    auto setShader(ShaderType type) -> void;

    // Get current shader type
    [[nodiscard]] auto currentShader() const noexcept -> ShaderType;

    // Set shader parameters
    auto setParams(const ShaderParams& params) -> void;

    // Get current parameters
    [[nodiscard]] auto params() const noexcept -> ShaderParams;

    // Process a video frame with current shader
    [[nodiscard]] auto processFrame(const VideoFrame& input) -> ProcessedFrame;

    // Process frame with specific shader type
    [[nodiscard]] auto processFrame(const VideoFrame& input, ShaderType shader) -> ProcessedFrame;

    // Add a custom Metal shader
    [[nodiscard]] auto addCustomShader(std::string_view name, std::string_view metalSource) -> ShaderHandle;

    // Process with custom shader
    [[nodiscard]] auto processFrameCustom(const VideoFrame& input, ShaderHandle shader) -> ProcessedFrame;

    // Get list of available shader names
    [[nodiscard]] auto availableShaders() const -> std::vector<std::string>;

private:
    std::unique_ptr<ShaderProcessorImpl> impl_;
};

} // namespace kevsmoq
