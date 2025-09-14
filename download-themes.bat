@echo off
setlocal enabledelayedexpansion

echo Starting theme download process...
echo Processing themes 1-200 from GitHub-links.md

if not exist themes mkdir themes

set /a count=0
set /a success=0
set /a failed=0

for /f "tokens=*" %%i in (GitHub-links.md) do (
    set line=%%i
    if "!line:~0,1!"=="*" (
        set /a count+=1
        if !count! leq 200 (
            set url=!line:~2!
            for /f "tokens=5 delims=/" %%j in ("!url!") do set theme=%%j
            echo Processing !count!: !theme!
            
            if not exist "themes\!theme!" (
                git clone --depth 1 "!url!" "themes\!theme!" >nul 2>&1
                if exist "themes\!theme!" (
                    echo   Success: !theme!
                    set /a success+=1
                ) else (
                    echo   Failed: !theme!
                    set /a failed+=1
                )
            ) else (
                echo   Already exists: !theme!
                set /a success+=1
            )
            timeout /t 1 /nobreak >nul
        )
    )
)

echo.
echo Download Summary:
echo Processed: %count%
echo Successful: %success%
echo Failed: %failed%
pause
