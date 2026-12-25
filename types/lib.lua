---@alias ToolDescriptor { name: string, description: string, versions: BackendListVersionsResult | fun(): BackendListVersionsResult }

---@class ZephyrSdkToolOptions
---@field target string  Toolchain passed to `setup.sh -t` (e.g. "arm-zephyr-eabi")
---@field llvm?  boolean Whether to install the llvm toolchain as part of the ZephyrSDK install

---@class WestToolOptions
---@field additional_requirements? string | string[] Extra requirements files for the west shim

return nil
