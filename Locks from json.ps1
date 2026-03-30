# Requires: Azure CLI (az) logged in and set to the correct subscription.
#   az login
#   az account set --subscription <SUBSCRIPTION_ID>

param(
    [string]$BackupFile = "rg-lock-backup1.json",
    [switch]$WhatIf,              # Use -WhatIf to preview without creating/updating
    [int]$MaxRetries = 2
)

# --- Helpers ---

function Normalize-LockType {
    param([string]$level)
    if ($level -match '^(?:cannotdelete|canNotDelete)$') { return 'CanNotDelete' }
    if ($level -match '^(?:readonly|readOnly)$')         { return 'ReadOnly' }
    # Default to CanNotDelete if unexpected
    return 'CanNotDelete'
}

function Get-ParentResourceId {
    param([string]$lockId)
    # Remove trailing ".../providers/Microsoft.Authorization/locks/<lockName>"
    return ($lockId -replace '/providers/Microsoft\.Authorization/locks/[^/]+$', '')
}

function Invoke-AzCli {
    param([string]$Command, [int]$Retries = 0)

    for ($i = 0; $i -le $Retries; $i++) {
        try {
            # Write-Host "DEBUG> $Command"
            $output = Invoke-Expression $Command
            return $output
        } catch {
            if ($i -lt $Retries) {
                Start-Sleep -Seconds (2 * ($i + 1))
            } else {
                throw
            }
        }
    }
}

# --- Load backup ---

if (-not (Test-Path -LiteralPath $BackupFile)) {
    throw "Backup file not found: $BackupFile"
}

$locks = Get-Content -LiteralPath $BackupFile | ConvertFrom-Json

$created = 0
$updated = 0
$skipped = 0
$failed  = 0

foreach ($lock in $locks) {

    # Example lock.id (resource-level):
    # /subscriptions/<subId>/resourceGroups/<rg>/providers/<RP>/<type>/<name>.../providers/Microsoft.Authorization/locks/<lockName>
    $parentResourceId = Get-ParentResourceId -lockId $lock.id
    $lockName  = "$($lock.name)"
    $lockType  = Normalize-LockType -level "$($lock.level)"

    if ($WhatIf) {
        Write-Host "DRY-RUN: would ensure lock '$lockName' ($lockType) on resource: $parentResourceId"
        continue
    }

    try {
        # Idempotency check: is a lock with this name already present on this resource?
        # Returns level(s) if found (tsv makes it empty if none).
        $query = "[?name=='$lockName'].level | [0]"
        $existingLevel = Invoke-AzCli -Command `
            ("az lock list --resource " + ('"{0}"' -f $parentResourceId) + " --query " + ('"{0}"' -f $query) + " -o tsv") `
            -Retries $MaxRetries

        if ([string]::IsNullOrEmpty($existingLevel)) {
            # Create
            Invoke-AzCli -Command `
                ("az lock create --name " + ('"{0}"' -f $lockName) + " --lock-type " + ('"{0}"' -f $lockType) + " --resource " + ('"{0}"' -f $parentResourceId)) `
                -Retries $MaxRetries
            $created++
            Write-Host "✅ Created lock '$lockName' ($lockType) on: $parentResourceId"
        } else {
            # Compare levels (case-insensitive)
            if ($existingLevel -ieq $lockType) {
                $skipped++
                Write-Host "ℹ️ Lock '$lockName' already exists with level '$existingLevel' on: $parentResourceId — skipping"
            } else {
                # Update to desired level
                Invoke-AzCli -Command `
                    ("az lock update --name " + ('"{0}"' -f $lockName) + " --resource " + ('"{0}"' -f $parentResourceId) + " --lock-type " + ('"{0}"' -f $lockType)) `
                    -Retries $MaxRetries
                $updated++
                Write-Host "🔁 Updated lock '$lockName' from '$existingLevel' to '$lockType' on: $parentResourceId"
            }
        }
    } catch {
        $failed++
        Write-Warning "❌ Failed on lock '$lockName' for: $parentResourceId. Error: $($_.Exception.Message)"
    }
}

Write-Host ""
Write-Host "===== Summary ====="
Write-Host "Created: $created"
Write-Host "Updated: $updated"
Write-Host "Skipped : $skipped"
Write-Host "Failed  : $failed"