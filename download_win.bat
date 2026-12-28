@echo off
:: Downloads the latest Artifact Sizes app for Windows into Downloads.
:: Usage: download_win.bat [password]   (asks for the password if it isn't given)
:: No delayed expansion here: it would remove "!" from passwords.
setlocal disabledelayedexpansion

set "owner=zigobuko"
set "repo=artifact-sizes"
set "archive_password=%~1"

:: The work folder is inside Downloads, so the app can simply be moved out of it at the end.
set "downloads_dir=%USERPROFILE%\Downloads"
set "work_dir=%downloads_dir%\artifact-sizes_tmp_%RANDOM%%RANDOM%"
mkdir "%work_dir%" || goto :no_folder

:: The "latest release" page forwards to .../releases/tag/v<version>
set "latest_url="
for /f "delims=" %%U in ('curl -fsSLI -o nul -w "%%{url_effective}" "https://github.com/%owner%/%repo%/releases/latest"') do set "latest_url=%%U"
if not defined latest_url goto :no_connection
if "%latest_url:/releases/tag/=%"=="%latest_url%" goto :no_release
for %%T in ("%latest_url%") do set "tag=%%~nxT"
set "version=%tag%"
if /i "%tag:~0,1%"=="v" set "version=%tag:~1%"

:: Download the EXE (a self-extracting, password-protected archive)
set "filename=artifact-sizes-%version%-win-x64.exe"
echo Downloading %filename%...
curl -fL --progress-bar "https://github.com/%owner%/%repo%/releases/download/%tag%/%filename%" -o "%work_dir%\%filename%" || goto :no_download

:: Find 7-Zip: the registry gives its folder, otherwise try the usual ones
set "sevenzip_dir="
set "sevenzip="
for /f "tokens=2*" %%A in ('reg query "HKLM\SOFTWARE\7-Zip" /v Path 2^>nul') do set "sevenzip_dir=%%B"
if not defined sevenzip_dir for /f "tokens=2*" %%A in ('reg query "HKCU\SOFTWARE\7-Zip" /v Path 2^>nul') do set "sevenzip_dir=%%B"
if defined sevenzip_dir if exist "%sevenzip_dir%\7z.exe" set "sevenzip=%sevenzip_dir%\7z.exe"
if not defined sevenzip if exist "%ProgramFiles%\7-Zip\7z.exe" set "sevenzip=%ProgramFiles%\7-Zip\7z.exe"
if not defined sevenzip if exist "%ProgramFiles(x86)%\7-Zip\7z.exe" set "sevenzip=%ProgramFiles(x86)%\7-Zip\7z.exe"
if not defined sevenzip goto :run_exe

:: Ask for the password (not shown while typing)
if defined archive_password goto :extract
echo Password:
for /f "usebackq delims=" %%P in (`powershell -NoProfile -Command "$s = Read-Host -AsSecureString; (New-Object Net.NetworkCredential('', $s)).Password"`) do set "archive_password=%%P"
if not defined archive_password goto :no_password

:extract
echo Extracting...
"%sevenzip%" x "%work_dir%\%filename%" -p"%archive_password%" -o"%work_dir%\app" -y -bso0 -bse0 -bsp0
if errorlevel 1 goto :no_extract

:: The archive has one folder: the app
set "app_name="
for /f "delims=" %%D in ('dir "%work_dir%\app" /ad /b 2^>nul') do if not defined app_name set "app_name=%%D"
if not defined app_name goto :no_app

:: Date modified = now, so it is easy to find in Downloads
set "app_path=%work_dir%\app\%app_name%"
powershell -NoProfile -Command "(Get-Item -LiteralPath $env:app_path).LastWriteTime = Get-Date"

if exist "%downloads_dir%\%app_name%" goto :already_there
move "%app_path%" "%downloads_dir%\%app_name%" >nul || goto :no_move
rd /s /q "%work_dir%"
echo Done: %app_name% is in Downloads.
goto :finish

:already_there
rd /s /q "%work_dir%"
echo %app_name% is already in Downloads.
goto :finish

:run_exe
:: Without 7-Zip: the EXE asks for the password and extracts itself
move /y "%work_dir%\%filename%" "%downloads_dir%\%filename%" >nul || goto :no_move
rd /s /q "%work_dir%"
echo 7-Zip not found. Opening %filename%: enter the password in its window.
pushd "%downloads_dir%"
start "" "%filename%"
popd
goto :finish

:finish
:: Self-delete this script ("goto" without a label ends it first, so nothing is read from the deleted file)
(goto) 2>nul & del "%~f0"

:no_folder
echo ERROR: Can't create a folder in Downloads.
exit /b 1
:no_connection
echo ERROR: Can't reach the releases on GitHub. Check the internet connection.
goto :failed
:no_release
echo ERROR: No release found.
goto :failed
:no_download
echo ERROR: Couldn't download %filename%.
goto :failed
:no_password
echo ERROR: No password given.
goto :failed
:no_extract
echo ERROR: Couldn't extract the app. Check the password.
goto :failed
:no_app
echo ERROR: No app folder found in the archive.
goto :failed
:no_move
echo ERROR: Couldn't move the files to Downloads.
goto :failed

:failed
rd /s /q "%work_dir%"
exit /b 1
