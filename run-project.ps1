param(
    [ValidateSet('up', 'down', 'logs', 'status', 'build', 'backend', 'web-admin', 'web-restaurant', 'mobile-client', 'mobile-driver', 'mobile-devices')]
    [string]$Action = 'up',
    [string]$ApiBaseUrl = '',
    [string]$DeviceId = ''
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

function Invoke-ProjectCommand([string]$Executable, [string[]]$Arguments, [string]$Directory) {
    if (-not (Get-Command $Executable -ErrorAction SilentlyContinue)) {
        Write-Host "$Executable is not installed or is not available in PATH." -ForegroundColor Red
        exit 1
    }

    Push-Location -LiteralPath $Directory
    try {
        & $Executable @Arguments
        if ($LASTEXITCODE -ne 0) {
            exit $LASTEXITCODE
        }
    } finally {
        Pop-Location
    }
}

function Get-PortOwners([int]$Port) {
    $owners = @()
    $connections = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
    foreach ($connection in $connections) {
        $process = Get-Process -Id $connection.OwningProcess -ErrorAction SilentlyContinue
        $processName = if ($process) { $process.ProcessName } else { 'unknown' }
        $owners += [pscustomobject]@{ ProcessId = $connection.OwningProcess; ProcessName = $processName }
    }
    return @($owners | Sort-Object ProcessId -Unique)
}

function Assert-PortFree([int]$Port, [string]$Hint) {
    $owners = @(Get-PortOwners $Port)
    if ($owners.Count -gt 0) {
        $ownerText = ($owners | ForEach-Object { '{0} (PID {1})' -f $_.ProcessName, $_.ProcessId }) -join ', '
        Write-Host "Port $Port is already in use by $ownerText." -ForegroundColor Red
        Write-Host $Hint
        exit 1
    }
}

function Get-AvailablePort([int]$StartPort, [int[]]$ReservedPorts = @()) {
    $lastPort = [Math]::Min(65535, $StartPort + 100)
    for ($port = $StartPort; $port -le $lastPort; $port++) {
        if ($ReservedPorts -contains $port) { continue }
        if (@(Get-PortOwners $port).Count -gt 0) { continue }
        $listener = $null
        try {
            $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $port)
            $listener.Start()
            return $port
        } catch [System.Net.Sockets.SocketException] {
        } finally {
            if ($listener) { $listener.Stop() }
        }
    }
    throw "No available port found between $StartPort and $lastPort."
}

$dockerActions = @('up', 'down', 'logs', 'status', 'build')
if ($dockerActions -contains $Action) {
    $composeFile = Join-Path $root 'backend\docker-compose.yml'
    $envFile = Join-Path $root 'backend\.env'
    $envTemplate = Join-Path $root 'backend\.env.example'

    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        Write-Host 'Docker is not installed or is not available in PATH.' -ForegroundColor Red
        exit 1
    }

    if (-not (Test-Path -LiteralPath $envFile)) {
        Copy-Item -LiteralPath $envTemplate -Destination $envFile
        Write-Host 'A local backend\.env file was created from the example.' -ForegroundColor Yellow
        Write-Host 'Replace the example passwords and set a random JWT_SECRET of at least 32 characters.'
        Start-Process -FilePath 'notepad.exe' -ArgumentList ('"{0}"' -f $envFile) -Wait
    }

    $settings = @{}
    foreach ($line in Get-Content -LiteralPath $envFile) {
        if ($line -match '^\s*([^#=]+?)\s*=\s*(.*?)\s*$') {
            $settings[$matches[1].Trim()] = $matches[2].Trim()
        }
    }

    $composeArgs = @('--env-file', $envFile, '-f', $composeFile)
    if ($Action -eq 'up') {
        $runningServices = @(& docker compose @composeArgs ps --status running --services 2>$null)
        if ($LASTEXITCODE -ne 0) { $runningServices = @() }

        $publishedPorts = @(
            [pscustomobject]@{ Service = 'api'; Setting = 'API_PORT'; DefaultPort = '8080'; ContainerPort = '8080'; AutoSelect = $false },
            [pscustomobject]@{ Service = 'admin-web'; Setting = 'ADMIN_WEB_PORT'; DefaultPort = '4200'; ContainerPort = '80'; AutoSelect = $true },
            [pscustomobject]@{ Service = 'restaurant-web'; Setting = 'RESTAURANT_WEB_PORT'; DefaultPort = '4201'; ContainerPort = '80'; AutoSelect = $true }
        )
        $conflicts = @()
        $reservedPorts = @()
        $resolvedPorts = @{}
        foreach ($publishedPort in $publishedPorts) {
            $port = $publishedPort.DefaultPort
            $environmentPort = [Environment]::GetEnvironmentVariable($publishedPort.Setting, 'Process')
            if ($environmentPort -match '^\d+$') {
                $port = $environmentPort
            } elseif ($settings.ContainsKey($publishedPort.Setting) -and $settings[$publishedPort.Setting] -match '^\d+$') {
                $port = $settings[$publishedPort.Setting]
            }

            if ($runningServices -contains $publishedPort.Service) {
                $binding = @(& docker compose @composeArgs port $publishedPort.Service $publishedPort.ContainerPort 2>$null)
                $bindingExitCode = $LASTEXITCODE
                $bindingMatch = if ($bindingExitCode -eq 0 -and $binding.Count -gt 0) {
                    [regex]::Match($binding[0].Trim(), ':(\d+)$')
                }
                if ($bindingMatch -and $bindingMatch.Success) {
                    $port = $bindingMatch.Groups[1].Value
                } else {
                    $conflicts += "could not determine the published port for $($publishedPort.Service)"
                    continue
                }
            } else {
                $owners = @(Get-PortOwners ([int]$port))
                $portInUse = $owners.Count -gt 0 -or $reservedPorts -contains [int]$port
                if ($portInUse -and $publishedPort.AutoSelect) {
                    $port = Get-AvailablePort ([int]$port + 1) $reservedPorts
                } elseif ($portInUse) {
                    $ownerText = ($owners | ForEach-Object { '{0} (PID {1})' -f $_.ProcessName, $_.ProcessId }) -join ', '
                    $conflicts += "api port $port ($ownerText)"
                }
            }
            $resolvedPorts[$publishedPort.Service] = [int]$port
            if ($reservedPorts -notcontains [int]$port) { $reservedPorts += [int]$port }
        }
        if ($conflicts.Count -gt 0) {
            Write-Host "Cannot start Docker: $($conflicts -join '; ')." -ForegroundColor Red
            Write-Host 'Stop the local backend with Ctrl+C, then run .\run-project.ps1 up again. Docker web ports are selected automatically.'
            exit 1
        }
    }

    if ($Action -eq 'up') {
        $invalidSettings = @()
        foreach ($name in @('DB_PASSWORD', 'DB_ROOT_PASSWORD', 'JWT_SECRET', 'ADMIN_PASSWORD')) {
            if (-not $settings.ContainsKey($name) -or
                [string]::IsNullOrWhiteSpace($settings[$name]) -or
                $settings[$name] -like 'change-this*') {
                $invalidSettings += $name
            }
        }
        if ($settings.ContainsKey('JWT_SECRET') -and $settings['JWT_SECRET'].Length -lt 32) {
            $invalidSettings += 'JWT_SECRET (must contain at least 32 characters)'
        }
        if ($invalidSettings.Count -gt 0) {
            Write-Host "Update backend\.env before continuing: $($invalidSettings -join ', ')." -ForegroundColor Red
            exit 1
        }
    }

    $dockerArgs = switch ($Action) {
        'up' { @('up', '--build') }
        'down' { @('down') }
        'logs' { @('logs', '--follow') }
        'status' { @('ps') }
        'build' { @('build') }
    }

    if ($Action -eq 'up') {
        Write-Host 'Starting Wasalli containers. Press Ctrl+C to stop following the output.'
        Write-Host "Web admin: http://localhost:$($resolvedPorts['admin-web']) | Restaurant: http://localhost:$($resolvedPorts['restaurant-web']) | API: http://localhost:$($resolvedPorts['api'])"
    }

    $allArgs = $composeArgs + $dockerArgs
    $previousWebPorts = @{}
    if ($Action -eq 'up') {
        foreach ($service in @(
            [pscustomobject]@{ Name = 'admin-web'; Setting = 'ADMIN_WEB_PORT' },
            [pscustomobject]@{ Name = 'restaurant-web'; Setting = 'RESTAURANT_WEB_PORT' }
        )) {
            $previousWebPorts[$service.Setting] = [Environment]::GetEnvironmentVariable($service.Setting, 'Process')
            [Environment]::SetEnvironmentVariable($service.Setting, [string]$resolvedPorts[$service.Name], 'Process')
        }
    }
    try {
        & docker compose @allArgs
        $composeExitCode = $LASTEXITCODE
    } finally {
        foreach ($setting in $previousWebPorts.Keys) {
            [Environment]::SetEnvironmentVariable($setting, $previousWebPorts[$setting], 'Process')
        }
    }
    if ($composeExitCode -ne 0) { exit $composeExitCode }
    exit 0
}

$backend = Join-Path $root 'backend'
$frontend = Join-Path $root 'frontend'
$mobile = Join-Path $root 'mobile'

switch ($Action) {
    'backend' {
        Assert-PortFree 8080 'Stop Docker with .\run-project.ps1 down, or stop the other process using port 8080.'
        Write-Host 'Starting backend in dev mode with H2 and demo accounts on http://localhost:8080.'
        Invoke-ProjectCommand 'mvn' @('spring-boot:run') $backend
    }
    'web-admin' {
        $port = Get-AvailablePort 4200
        if (-not (Test-Path (Join-Path $frontend 'node_modules'))) {
            Invoke-ProjectCommand 'npm' @('install', '--legacy-peer-deps') $frontend
        }
        Write-Host "Starting web admin at http://localhost:$port. Run the backend in another terminal."
        Invoke-ProjectCommand 'npm' @('start', '--', 'admin', '--port', "$port") $frontend
    }
    'web-restaurant' {
        $port = Get-AvailablePort 4201
        if (-not (Test-Path (Join-Path $frontend 'node_modules'))) {
            Invoke-ProjectCommand 'npm' @('install', '--legacy-peer-deps') $frontend
        }
        Write-Host "Starting restaurant web at http://localhost:$port. Run the backend in another terminal."
        Invoke-ProjectCommand 'npm' @('start', '--', 'restaurant', '--port', "$port") $frontend
    }
    'mobile-devices' {
        Invoke-ProjectCommand 'flutter' @('devices') (Join-Path $mobile 'client_app')
    }
    { $_ -in @('mobile-client', 'mobile-driver') } {
        $app = if ($Action -eq 'mobile-client') { 'client_app' } else { 'driver_app' }
        $appDirectory = Join-Path $mobile $app
        Invoke-ProjectCommand 'flutter' @('pub', 'get') $appDirectory

        $launchDeviceId = $DeviceId
        if ([string]::IsNullOrWhiteSpace($launchDeviceId)) {
            $launchDeviceId = 'chrome'
            Write-Host 'No device selected; defaulting to Chrome. Use -DeviceId <id> for another device.'
        }

        $flutterArgs = @('run')
        $flutterArgs += @('-d', $launchDeviceId)
        if ($launchDeviceId -eq 'chrome') {
            Write-Host 'Flutter will choose an available web port.'
        }
        if (-not [string]::IsNullOrWhiteSpace($ApiBaseUrl)) {
            $flutterArgs += "--dart-define=API_BASE_URL=$ApiBaseUrl"
        }

        Write-Host "Starting $app. Run the backend separately; default API URL is localhost on Chrome/desktop or 10.0.2.2 on Android emulator."
        if (-not [string]::IsNullOrWhiteSpace($ApiBaseUrl)) {
            Write-Host "Using API: $ApiBaseUrl"
        }
        Invoke-ProjectCommand 'flutter' $flutterArgs $appDirectory
    }
}
