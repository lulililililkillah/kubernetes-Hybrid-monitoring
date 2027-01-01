#Requires -Version 5.1
#Requires -RunAsAdministrator

[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($env:COMPUTERNAME -ine 'lab-win-worker') {
    throw 'Run only on the lab-win-worker Windows Server VM.'
}

$os = Get-CimInstance Win32_OperatingSystem
if ($os.BuildNumber -ne '26100' -or $os.ProductType -eq 1) {
    throw 'The lab worker requires the Windows Server 2025 build family.'
}

if (-not (Get-WindowsFeature -Name Containers).Installed) {
    $feature = Install-WindowsFeature -Name Containers
    if (-not $feature.Success) {
        throw 'The Containers Windows feature installation failed.'
    }
    Write-Output 'Restart the guest before running this script again.'
    return
}

$work = 'C:\Lab\Kubernetes'
$runtime = Join-Path $env:ProgramFiles 'containerd'
$binary = Join-Path $runtime 'containerd.exe'
$runtimeVersion = '2.4.4'
$toolsRevision = 'f2c8b58bcdefb05cea41b57a3ea91973a678fe4a'

New-Item -ItemType Directory -Force -Path $work, $runtime, 'C:\opt\cni\bin', 'C:\etc\cni\net.d' | Out-Null
if (-not (Test-Path -LiteralPath $binary)) {
    $archive = Join-Path $work "containerd-$runtimeVersion-windows-amd64.tar.gz"
    $release = "https://github.com/containerd/containerd/releases/download/v$runtimeVersion"
    Invoke-WebRequest -UseBasicParsing -Uri "$release/containerd-$runtimeVersion-windows-amd64.tar.gz" -OutFile $archive
    $digest = (Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash
    if ($digest -ine 'be874d11ee46a19f2e839dc73f5b49c6acc19a7674964226e6ca91ce7c8a247b') {
        throw 'The containerd archive did not match the selected release checksum.'
    }
    & tar.exe -xzf $archive --strip-components 1 -C $runtime
    if ($LASTEXITCODE -ne 0) {
        throw 'Extracting containerd failed.'
    }
}
if ((& $binary --version) -notmatch ('v' + [regex]::Escape($runtimeVersion) + '\s')) {
    throw 'Existing containerd does not match the lab pin.'
}

$config = Join-Path $runtime 'config.toml'
if (-not (Get-Service -Name containerd -ErrorAction SilentlyContinue)) {
    if (Test-Path -LiteralPath $config) {
        throw 'Review the existing containerd config before registering the service.'
    }
    @'
version = 3
[plugins.'io.containerd.cri.v1.runtime'.cni]
  bin_dirs = ['C:/opt/cni/bin']
  conf_dir = 'C:/etc/cni/net.d'
'@ | Set-Content -LiteralPath $config -Encoding Ascii
    & $binary --config $config --register-service
    if ($LASTEXITCODE -ne 0) {
        throw 'Registering containerd failed.'
    }
}
Start-Service -Name containerd

if (-not (Get-Service -Name kubelet -ErrorAction SilentlyContinue)) {
    $prepare = Join-Path $work 'PrepareNode.ps1'
    $source = "https://raw.githubusercontent.com/kubernetes-sigs/sig-windows-tools/$toolsRevision/hostprocess/PrepareNode.ps1"
    Invoke-WebRequest -UseBasicParsing -Uri $source -OutFile $prepare
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $prepare).Hash
    if ($hash -ine '5fb75bb136b83be01bae3225e0ddf7120647626d3c794bc9baf6d718dcc0c4d8') {
        throw 'The Windows preparation script did not match its pinned source.'
    }
    Unblock-File -LiteralPath $prepare
    Push-Location $work
    try {
        & $prepare -KubernetesVersion v1.36.8
    } finally {
        Pop-Location
    }
}
Get-Service -Name containerd,kubelet
