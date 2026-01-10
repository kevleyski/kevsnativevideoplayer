# KevsMoQ iOS App

A native video player with shaders

Copyright (c) Pyrmont Brewery 2025. All rights reserved.  
Author: Kevin Staunton-Lambert

## Build Commands

### Build for Simulator
```bash
bazel build //:KevsMoQ --config=simulator
```

### Build for Device
```bash
bazel build //:KevsMoQ_Device --config=device
```

### Deploy to Simulator
```bash
bazel build //:deploy_simulator --config=simulator
```

### Deploy to Device
```bash
bazel build //:deploy_device --config=device
```

## Utility Commands

### List Available Simulators
```bash
bazel build //:list_simulators
cat bazel-bin/list_simulators.txt
```

### List Connected Devices
```bash
bazel build //:list_devices
cat bazel-bin/list_devices.txt
```

### Clean Build
```bash
bazel clean
```

### Deep Clean
```bash
bazel clean --expunge
```

## Environment Variables

### Custom Simulator
```bash
SIMULATOR_NAME="iPhone 17 Pro" bazel build //:deploy_simulator --config=simulator
```

### Custom Device UDID
```bash
DEVICE_UDID_OVERRIDE="00008030-..." bazel build //:deploy_device --config=device
```

## Build Configurations

### Debug (default)
```bash
bazel build //:KevsMoQ --config=simulator --config=debug
```

### Release
```bash
bazel build //:KevsMoQ --config=simulator --config=release
