@echo off
setlocal

powershell -NoProfile -ExecutionPolicy Bypass -Command "if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) { Invoke-RestMethod -Uri https://get.scoop.sh | Invoke-Expression }"
if errorlevel 1 (
    echo Failed to install Scoop.
    pause
    exit /b 1
)

set "PATH=%USERPROFILE%\scoop\shims;%PATH%"

call scoop install git 7zip neovim gcc tree-sitter ripgrep fd yazi nodejs-lts
if errorlevel 1 (
    echo Failed to install dependencies.
    pause
    exit /b 1
)

call scoop bucket add extras >nul 2>&1
call scoop install vcredist2022

setx CC gcc >nul

set "NVIM_EXE=%USERPROFILE%\scoop\apps\neovim\current\bin\nvim.exe"

call scoop shim add vim "%NVIM_EXE%" >nul

reg add "HKCU\Software\Classes\*\shell\OpenWithNeovim" /ve /d "Open with Neovim" /f >nul
reg add "HKCU\Software\Classes\*\shell\OpenWithNeovim" /v "Icon" /d "\"%NVIM_EXE%\",0" /f >nul
reg add "HKCU\Software\Classes\*\shell\OpenWithNeovim\command" /ve /d "\"%NVIM_EXE%\" \"%%1\"" /f >nul

reg add "HKCU\Software\Classes\Directory\shell\OpenWithNeovim" /ve /d "Open with Neovim" /f >nul
reg add "HKCU\Software\Classes\Directory\shell\OpenWithNeovim" /v "Icon" /d "\"%NVIM_EXE%\",0" /f >nul
reg add "HKCU\Software\Classes\Directory\shell\OpenWithNeovim\command" /ve /d "\"%NVIM_EXE%\" \"%%1\"" /f >nul

reg add "HKCU\Software\Classes\Directory\Background\shell\OpenWithNeovim" /ve /d "Open Neovim here" /f >nul
reg add "HKCU\Software\Classes\Directory\Background\shell\OpenWithNeovim" /v "Icon" /d "\"%NVIM_EXE%\",0" /f >nul
reg add "HKCU\Software\Classes\Directory\Background\shell\OpenWithNeovim\command" /ve /d "\"%NVIM_EXE%\" \"%%V\"" /f >nul

set "NVIM_DIR=%LOCALAPPDATA%\nvim"
set "REPO_URL=https://github.com/EduHoff/eduhoff-neovim.git"

if exist "%NVIM_DIR%\.git" (
    git -C "%NVIM_DIR%" pull
) else (
    if exist "%NVIM_DIR%" (
        move "%NVIM_DIR%" "%NVIM_DIR%.bak" >nul
    )
    git clone "%REPO_URL%" "%NVIM_DIR%"
)

if errorlevel 1 (
    echo Failed to clone Neovim configuration.
    pause
    exit /b 1
)

echo.
echo Setup complete. Close this window, open a new terminal, and run: nvim (or vim)
pause
