# Read-only inventory for Snapdragon X / Windows ARM64 bring-up.
# This script does not install software, change drivers, modify boot settings, or access user files.

$ErrorActionPreference = "Continue"

function Get-CimRows {
    param([Parameter(Mandatory=$true)][string]$ClassName)
    try {
        return @(Get-CimInstance -ClassName $ClassName -ErrorAction Stop)
    }
    catch {
        return @()
    }
}

$os = Get-CimRows -ClassName "Win32_OperatingSystem" | Select-Object -First 1
$computer = Get-CimRows -ClassName "Win32_ComputerSystem" | Select-Object -First 1
$processors = Get-CimRows -ClassName "Win32_Processor"
$video = Get-CimRows -ClassName "Win32_VideoController"

$pnp = @(Get-CimRows -ClassName "Win32_PnPEntity" |
    Where-Object { $_.Name -match "Qualcomm|Hexagon|Neural|NPU|Adreno" } |
    Select-Object Name, Manufacturer, PNPClass, Status)

$qualcommDrivers = @(Get-CimRows -ClassName "Win32_PnPSignedDriver" |
    Where-Object {
        $_.DeviceName -match "Qualcomm|Hexagon|Neural|NPU|Adreno" -or
        $_.DriverProviderName -match "Qualcomm"
    } |
    Select-Object DeviceName, DriverProviderName, DriverVersion, DriverDate)

$toolNames = @("cmake", "clang", "clang-cl", "ninja", "git", "python", "py")
$tools = @(
    foreach ($name in $toolNames) {
        $command = Get-Command $name -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) {
            [ordered]@{ Name = $name; Path = $command.Source }
        }
    }
)

$sdkVariables = @(
    "OPENCL_SDK_ROOT",
    "HEXAGON_SDK_ROOT",
    "HEXAGON_TOOLS_ROOT",
    "WINDOWS_SDK_BIN"
)
$sdkEnvironment = [ordered]@{}
foreach ($name in $sdkVariables) {
    $sdkEnvironment[$name] = [Environment]::GetEnvironmentVariable($name)
}

$nativeArchitecture = $env:PROCESSOR_ARCHITEW6432
if (-not $nativeArchitecture) {
    $nativeArchitecture = $env:PROCESSOR_ARCHITECTURE
}

$result = [ordered]@{
    InventoryVersion = 1
    System = [ordered]@{
        Manufacturer = if ($computer) { $computer.Manufacturer } else { $null }
        Model = if ($computer) { $computer.Model } else { $null }
        WindowsCaption = if ($os) { $os.Caption } else { $null }
        WindowsVersion = if ($os) { $os.Version } else { $null }
        WindowsBuild = if ($os) { $os.BuildNumber } else { $null }
        ProcessArchitecture = $env:PROCESSOR_ARCHITECTURE
        NativeArchitecture = $nativeArchitecture
        TotalPhysicalMemoryGiB = if ($computer) {
            [math]::Round([double]$computer.TotalPhysicalMemory / 1GB, 1)
        } else { $null }
    }
    CPU = @($processors | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, MaxClockSpeed)
    DisplayAdapters = @($video | Select-Object Name, VideoProcessor, DriverVersion, DriverDate)
    QualcommNpuAndGpuDevices = $pnp
    QualcommDrivers = $qualcommDrivers
    DevelopmentTools = $tools
    SdkEnvironment = $sdkEnvironment
}

$result | ConvertTo-Json -Depth 6
