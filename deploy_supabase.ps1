# VYOM One-Click Supabase Deployment Script
# Auto-loads SUPABASE_ACCESS_TOKEN and SUPABASE_PROJECT_ID from .env if present.
# If SUPABASE_ACCESS_TOKEN is not in .env, run `npx --yes supabase login` once first.

$ErrorActionPreference = "Stop"

# Load .env variables into process scope (without printing any secret values)
if (Test-Path ".env") {
    Get-Content ".env" | ForEach-Object {
        if ($_ -match '^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$') {
            $k = $matches[1]
            $v = $matches[2].Trim().Trim('"').Trim("'")
            if ($v -and -not [Environment]::GetEnvironmentVariable($k, "Process")) {
                [Environment]::SetEnvironmentVariable($k, $v, "Process")
            }
        }
    }
}

function Invoke-Supabase {
    param([Parameter(ValueFromRemainingArguments = $true)][string[]]$Args)
    if (Get-Command supabase -ErrorAction SilentlyContinue) {
        & supabase @Args
    } else {
        & npx.cmd --yes supabase @Args
    }
    if ($LASTEXITCODE -ne 0) {
        throw "Supabase command failed with exit code $LASTEXITCODE"
    }
}

$projectId = [Environment]::GetEnvironmentVariable("SUPABASE_PROJECT_ID", "Process")
if ($projectId) {
    Write-Host "1. Linking Supabase project ($projectId)..." -ForegroundColor Cyan
    Invoke-Supabase link --project-ref $projectId
}

Write-Host "2. Pushing pending database migrations..." -ForegroundColor Cyan
Invoke-Supabase db push

Write-Host "3. Deploying missing Edge Functions..." -ForegroundColor Cyan
Invoke-Supabase functions deploy call-turn-credentials
Invoke-Supabase functions deploy send-incoming-call-notification
Invoke-Supabase functions deploy verify-play-purchase

Write-Host "4. Re-deploying updated core Edge Functions..." -ForegroundColor Cyan
Invoke-Supabase functions deploy ai-wingman
Invoke-Supabase functions deploy delete-account
Invoke-Supabase functions deploy r2-media

Write-Host "Deployment complete. Verify tables & functions in Supabase Dashboard." -ForegroundColor Green
