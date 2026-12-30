#
# Module manifest for 1E Powershell Toolkit Module'
#
# For legacy compatibility, modify the DefaultCommandPrefix value at the end of this manifest appropriately

@{

    # Script module or binary module file associated with this manifest.
    RootModule           = 'PS1EToolkit.psm1'

    # Version number of this module.
    ModuleVersion        = '1.2.34'

    # Supported PSEditions
    # CompatiblePSEditions = @()

    # ID used to uniquely identify this module
    GUID                 = '2860026b-362c-4e22-a4c0-e9a6c70fea86'

    # Author of this module
    Author               = 'Andrew Mayo, Dan Cunningham'

    # Company or vendor of this module
    CompanyName          = '1E'

    # Copyright statement for this module
    Copyright            = '(c) 2020- 1E Limited. All rights reserved.'

    # Description of the functionality provided by this module
    Description          = 'A powershell module to interface with the 1E platform.'

    # Minimum version of the Windows PowerShell engine required by this module
    PowerShellVersion    = '5.1'

    # Name of the Windows PowerShell host required by this module
    # PowerShellHostName = ''

    # Minimum version of the Windows PowerShell host required by this module
    # PowerShellHostVersion = ''

    # Minimum version of Microsoft .NET Framework required by this module. This prerequisite is valid for the PowerShell Desktop edition only.
    # DotNetFrameworkVersion = ''

    # Minimum version of the common language runtime (CLR) required by this module. This prerequisite is valid for the PowerShell Desktop edition only.
    # CLRVersion = ''

    # Processor architecture (None, X86, Amd64) required by this module
    # ProcessorArchitecture = ''

    # Modules that must be imported into the global environment prior to importing this module
    # RequiredModules = @()

    # Assemblies that must be loaded prior to importing this module
    # RequiredAssemblies = @()

    # Script files (.ps1) that are run in the caller's environment prior to importing this module.
    # ScriptsToProcess = @()

    # Type files (.ps1xml) to be loaded when importing this module
    # TypesToProcess = @()

    # Format files (.ps1xml) to be loaded when importing this module
    # FormatsToProcess = @()

    # Modules to import as nested modules of the module specified in RootModule/ModuleToProcess
    # NestedModules = @()

    # Functions to export from this module, for best performance, do not use wildcards and do not delete the entry, use an empty array if there are no functions to export.
    FunctionsToExport    = @(
        'Get-AnnouncementResponse',
        'Invoke-Instruction',
        'Search-Instruction',
        'Set-Server',
        'Get-Server',
        'Get-Version',
        'Get-RespondingDeviceCount',
        'Get-RespondingDevice',
        'Get-Device',
        'New-CmdLet',
        'New-InstructionSet',
        'Get-InstructionInSet',
        'Remove-Instruction',
        'Publish-Instruction',
        'Get-InstructionId',
        'Get-Instruction',
        'Move-Instruction',
        'Get-InstructionSet',
        'Get-ActiveInstruction',
        'Get-DeviceTag',
        'Get-DeviceTagValue',
        'ConvertFrom-Raw',
        'Optimize-Memory',
        'Get-InstructionStatus',
        'Stop-Instruction',
        'Get-InstructionStatistics',
        'Get-TargetFileInstructionStatus',
        'Get-InstructionHistory',
        'Get-InstructionStatusDesc',
        'Get-WorkflowStateDesc',
        'Get-InstructionMetaData',
        'Get-InstructionResult',
        'Get-TargetFromFile',
        'Approve-Instruction',
        'Deny-Instruction',
        'Set-InstructionAuthToken',
        'Get-Scope',
        'Get-Filter',
        'Get-VersionAsString',
        'Restart-Instruction',
        'Get-ManagementGroup',
        'Get-Notification',
        'Get-ApprovalNotification',
        'Get-InstructionXml',
        'Set-InstructionXml',
        'Export-Instruction',
        'Remove-InstructionSet',
        'Invoke-OSQuery',
        'Invoke-ActivityQuery',
        'Get-Consumer',
        'Add-Consumer',
        'Remove-Consumer',
        'Update-Consumer',
        'Get-Connector',
        'Update-Connector',
        'Get-ConnectorType',
        'Add-DeviceTagValue',
        'Remove-DeviceTagValue',
        'Add-DeviceTag',
        'Remove-DeviceTag',
        'Get-DeviceTagName',
        'Get-DeviceTagId',
        'New-CmdletFromFile',
        'Get-ResultAsCsvFile',
        'Get-LastInstructionId',
        'Get-LastInstructionState',
        'Get-TargetFqdn',
        'Get-InstructionTargetFqdn',
        'Get-ComponentHealth',
        'Get-EventSource',
        'Add-EventSource',
        'Remove-EventSource',
        'Update-EventSource',
        'Get-EventSubscription',
        'Update-EventSubscription',
        'Get-EventSubscriptionAssignment',
        'Add-EventSubscriptionAssignment',
        'Add-EventSubscription',
        'Remove-EventSubscription',
        'Remove-EventSubscriptionAssignment',
        'Publish-Fragment',
        'Remove-Fragment',
        'Get-Fragment',
        'Get-FragmentParameter',
        'Get-AllFragment',
        'Get-FragmentRule',
        'Get-Policy',
        'Get-AllPolicy',
        'Get-PolicyAssignment',
        'Get-PolicyDeviceStatus',
        'Get-PolicyRuleStatus',
        'Get-PolicyRuleResponseHistory',
        'Get-PolicyViewRuleStatus',
        'Get-PolicyRuleDeviceStatus',
        'Get-PolicyEffectiveness',
        'Get-PolicyRuleRemediation',
        'Get-PolicyChange',
        'Add-PolicyAssignment',
        'Remove-PolicyAssignment',
        'Send-Policy',
        'Remove-Policy',
        'Enable-Policy',
        'Disable-Policy',
        'Add-Policy',
        'Add-PolicyRule',
        'Get-PolicyRule',
        'Remove-PolicyRule',
        'Get-AllRule',
        'Get-RuleHistory',
        'Get-RulePolicy',
        'Update-Rule',
        'Get-RuleParameter',
        'Add-Rule',
        'Get-AllTriggerTemplate',
        'Get-TriggerTemplate',
        'Remove-TriggerTemplate',
        'Add-TriggerTemplate',
        'Get-TriggerTemplateParameter',
        'Get-Rule',
        'Remove-Rule',
        'Get-SystemTopography',
        'Get-SystemStatistics',
        'Get-Principal',
        'Get-AdminPrincipal',
        'Get-Role',
        'Add-Role',
        'Remove-Role',
        'Get-PrincipalRole',
        'Get-RolePrincipal',
        'Add-Principal',
        'Update-Principal',
        'Remove-Principal',
        'Add-RoleToPrincipal',
        'Remove-RoleFromPrincipal',
        'Get-ManagementGroupForRole',
        'Get-PermissionForRole',
        'Get-PermissionForPrincipal',
        'Add-PermissionToRole',
        'Remove-Permission',
        'Get-Permission',
        'Get-SecurableType',
        'New-SecurableType',
        'Remove-SecurableType',
        'Get-OperationForSecurableType',
        'New-OperationForSecurableType',
        'Remove-OperationForSecurableType',
        'Invoke-Dynamic',
        'Get-InstructionPrefix',
        'Set-InstructionPrefix',
        'Get-DynamicInstructionSet',
        'Set-DynamicInstructionSet',
        'New-InstructionXml',
        'Protect-InstructionXml',
        'New-Resource',
        'Get-ResourceInfo',
        'Export-Resource',
        'New-InstructionXmlForMethod',
        'Get-MethodParameter',
        'Get-MethodSchema',
        'Export-Fragment',
        'Get-DefaultConsumer',
        'Set-DefaultConsumer',
        'Get-ToolkitVersion',
        'Get-DeviceList',
        'Invoke-SyncInstruction',
        'Set-InstructionsetIcon',
        'Get-MethodInfo',
        'Get-SLAManagementGroupRuleAttribute',
        'Set-Credential',
        'Get-Credential',
        'Remove-Credential',
        'Invoke-WMIQuery',
        'Set-ProxyCredentials',
        'Get-PrincipalRoleManagementGroup',
        'Add-PrincipalRoleManagementGroup',
        'Remove-PrincipalRoleManagementGroup',
        'Get-SLAComponentHealth',
        'Get-SLAManagementGroup',
        'Get-SLAManagementGroupById',
        'New-SLAManagementGroup',
        'Get-SLAManagementGroupRule',
        'Remove-SLAManagementGroup',
        'Sync-SLAManagementGroup', 
        'Get-SLARepository',
        'Update-SLAManagementGroup',
        'New-SLADirectManagementGroup',
        'Update-SLADirectManagementGroupExclusionMgIds',
        'Set-SLADirectManagementGroup',
        'Set-SLADirectManagementGroupFromFile',
        'Get-InvestigationCategory',
        'Get-InvestigationCategoryMetric',
        'Get-InvestigationCategoryAttribute',
        'Get-MetricInformation',
        'Get-Survey',
        'Get-SurveyResponse',
        'Enable-Survey',
        'Disable-Survey',
        'Remove-Survey',
        'Export-Survey',
        'Import-Survey',
        'Set-SurveyManagementGroup',
        'Get-Topic',
        'Get-ManagementGroupReadPermission',
        'Get-ManagementGroupWritePermission',
        'Get-ManagementGroupDependency',
        'Get-SLAManagementGroupDevice',
        'Publish-ConditionalAction',
        'Get-ConditionalAction',
        'Remove-ConditionalAction',
        'Publish-Schedule',
        'Get-Schedule',
        'Remove-Schedule',
        'Get-ScheduleActivation',
        'Get-ScheduleParam',
        'Get-InstructionResultFqdn',
        'Set-Manifest',
        'Export-Policy',
        'Get-JwtPrincipalMapping',
        'Add-JwtPrincipalMapping',
        'Remove-JwtPrincipalMapping',
        'Get-CertificateThumbprint',
        'Get-AuthToken',
        'Set-AuthToken',
        'Update-AuthToken',
        'Revoke-AuthToken',
        'Get-BearerToken',
        'Get-MetadataEndpoint',
        'Get-PlatformToken',
        'Get-Jwt',
        'Get-SignedJwt',
        'Get-JwtHeader',
        'Invoke-ProductPackDeploymentTool',
        'Get-Application',
        'Get-Configuration',
        'Get-GroupMember',
        'Get-JwkFromCertificate',
        'Get-CertificateFromKeyVault',
        'Add-AxmDatadogConfiguration',
        'Enable-AxmDatadogIntegration',
        'Get-ExportedResult',
        'Get-ExportedResultSet',
        'Remove-ExportedResultSet',
        'Convert-Principal',
        'Get-CertificateFromStore',
        'Get-ConfigurationSettings',
        'Get-ConfigurationSetting',
        'Set-ConfigurationSetting',
        'Invoke-IdentityProviderApi',
        'Get-LicenseInfo',
        'Connect-PowerBI',
        'Update-Resource',
        'Get-ManagementGroupDraft',
        'New-ManagementGroupDraft',
        'Update-ManagementGroupDraft',
        'Update-ManagementGroupFromDraft'
        'Remove-ManagementGroupDraft',
        'Get-ManagementGroupRevisions',
        'Invoke-ManagementGroupDraftSimulation',
        'Get-ManagementGroupDraftSimulationStatus',
        'Get-ManagementGroupDraftSimulateDevices',
        'Get-ManagementGroupDraftLifeTimeInHours',
        'Get-WindowsAdCertificateInfo',
        'Get-WindowsAdCertificate',
        'Remove-WindowsAdCertificate',
        'Set-WindowsAdCertificate',
        'Update-InstructionInfo',
        'Get-InstructionInfo',
        'Set-TenantId',
        'Set-DefaultInstructionSigningCert',
        'Search-WindowsADUser',
        'Invoke-InventoryRebuild',
        'Get-CachedUser',
        'Add-CachedUser',
        'Remove-CachedUser',
        'Update-CachedUser',
        'Get-CachedUserGroupMembership',
        'Add-CachedUserGroupMembership',
        'Remove-CachedUserGroupMembership',
        'Get-GroupCachedUserMembership',
        'Get-IdPCertificate',
        'Set-IdPCertificate',
        'Get-DataAccessToken',
        'Add-DataAccessToken',
        'Remove-DataAccessToken',
        'Enable-DataAccess',
        'Disable-DataAccess',
        'Get-DataAccess',
        'Invoke-PersistentInstruction',
        'Get-PersistentInstruction',
        'Get-PersistentInstructionHistory',
        'Stop-PersistentInstruction',
    	'Publish-Rule',
    	'Publish-TriggerTemplate',
    	'Publish-ProductPack',
    	'Publish-Policy',
        'Get-SharedSecret',
        'Add-SharedSecret',
        'Remove-SharedSecret'
    )


    # Cmdlets to export from this module, for best performance, do not use wildcards and do not delete the entry, use an empty array if there are no cmdlets to export.
    CmdletsToExport      = @()

    # Variables to export from this module
    # VariablesToExport = @()

    # Aliases to export from this module, for best performance, do not use wildcards and do not delete the entry, use an empty array if there are no aliases to export.
    AliasesToExport      = @()

    # DSC resources to export from this module
    # DscResourcesToExport = @()

    # List of all modules packaged with this module
    # ModuleList = @()

    # List of all files packaged with this module
    # FileList = @()

    # Private data to pass to the module specified in RootModule/ModuleToProcess. This may also contain a PSData hashtable with additional module metadata used by PowerShell.
    PrivateData = @{

        PSData = @{

            # Tags applied to this module. These help with module discovery in online galleries.
            Tags         = '1e, platform'

            # ReleaseNotes of this module
            ReleaseNotes = ''

            # Prerelease string of this module
            # Prerelease = ''

            # Flag to indicate whether the module requires explicit user acceptance for install/update/save
            # RequireLicenseAcceptance = $false

            # External dependent modules of this module
            # ExternalModuleDependencies = @()

        } # End of PSData hashtable

    } # End of PrivateData hashtable

    # HelpInfo URI of this module
    # HelpInfoURI = ''

    # Default prefix for commands exported from this module. Override the default prefix using Import-Module -Prefix.
    DefaultCommandPrefix = '1E'

}

# SIG # Begin signature block
# MIIvOgYJKoZIhvcNAQcCoIIvKzCCLycCAQExDzANBglghkgBZQMEAgEFADB5Bgor
# BgEEAYI3AgEEoGswaTA0BgorBgEEAYI3AgEeMCYCAwEAAAQQH8w7YFlLCE63JNLG
# KX7zUQIBAAIBAAIBAAIBAAIBADAxMA0GCWCGSAFlAwQCAQUABCAKHylQhqoPK8MA
# g3OMHYj6RH6LnvP8IQtxuk9tso1PsqCCE9MwggWQMIIDeKADAgECAhAFmxtXno4h
# MuI5B72nd3VcMA0GCSqGSIb3DQEBDAUAMGIxCzAJBgNVBAYTAlVTMRUwEwYDVQQK
# EwxEaWdpQ2VydCBJbmMxGTAXBgNVBAsTEHd3dy5kaWdpY2VydC5jb20xITAfBgNV
# BAMTGERpZ2lDZXJ0IFRydXN0ZWQgUm9vdCBHNDAeFw0xMzA4MDExMjAwMDBaFw0z
# ODAxMTUxMjAwMDBaMGIxCzAJBgNVBAYTAlVTMRUwEwYDVQQKEwxEaWdpQ2VydCBJ
# bmMxGTAXBgNVBAsTEHd3dy5kaWdpY2VydC5jb20xITAfBgNVBAMTGERpZ2lDZXJ0
# IFRydXN0ZWQgUm9vdCBHNDCCAiIwDQYJKoZIhvcNAQEBBQADggIPADCCAgoCggIB
# AL/mkHNo3rvkXUo8MCIwaTPswqclLskhPfKK2FnC4SmnPVirdprNrnsbhA3EMB/z
# G6Q4FutWxpdtHauyefLKEdLkX9YFPFIPUh/GnhWlfr6fqVcWWVVyr2iTcMKyunWZ
# anMylNEQRBAu34LzB4TmdDttceItDBvuINXJIB1jKS3O7F5OyJP4IWGbNOsFxl7s
# Wxq868nPzaw0QF+xembud8hIqGZXV59UWI4MK7dPpzDZVu7Ke13jrclPXuU15zHL
# 2pNe3I6PgNq2kZhAkHnDeMe2scS1ahg4AxCN2NQ3pC4FfYj1gj4QkXCrVYJBMtfb
# BHMqbpEBfCFM1LyuGwN1XXhm2ToxRJozQL8I11pJpMLmqaBn3aQnvKFPObURWBf3
# JFxGj2T3wWmIdph2PVldQnaHiZdpekjw4KISG2aadMreSx7nDmOu5tTvkpI6nj3c
# AORFJYm2mkQZK37AlLTSYW3rM9nF30sEAMx9HJXDj/chsrIRt7t/8tWMcCxBYKqx
# YxhElRp2Yn72gLD76GSmM9GJB+G9t+ZDpBi4pncB4Q+UDCEdslQpJYls5Q5SUUd0
# viastkF13nqsX40/ybzTQRESW+UQUOsxxcpyFiIJ33xMdT9j7CFfxCBRa2+xq4aL
# T8LWRV+dIPyhHsXAj6KxfgommfXkaS+YHS312amyHeUbAgMBAAGjQjBAMA8GA1Ud
# EwEB/wQFMAMBAf8wDgYDVR0PAQH/BAQDAgGGMB0GA1UdDgQWBBTs1+OC0nFdZEzf
# Lmc/57qYrhwPTzANBgkqhkiG9w0BAQwFAAOCAgEAu2HZfalsvhfEkRvDoaIAjeNk
# aA9Wz3eucPn9mkqZucl4XAwMX+TmFClWCzZJXURj4K2clhhmGyMNPXnpbWvWVPjS
# PMFDQK4dUPVS/JA7u5iZaWvHwaeoaKQn3J35J64whbn2Z006Po9ZOSJTROvIXQPK
# 7VB6fWIhCoDIc2bRoAVgX+iltKevqPdtNZx8WorWojiZ83iL9E3SIAveBO6Mm0eB
# cg3AFDLvMFkuruBx8lbkapdvklBtlo1oepqyNhR6BvIkuQkRUNcIsbiJeoQjYUIp
# 5aPNoiBB19GcZNnqJqGLFNdMGbJQQXE9P01wI4YMStyB0swylIQNCAmXHE/A7msg
# dDDS4Dk0EIUhFQEI6FUy3nFJ2SgXUE3mvk3RdazQyvtBuEOlqtPDBURPLDab4vri
# RbgjU2wGb2dVf0a1TD9uKFp5JtKkqGKX0h7i7UqLvBv9R0oN32dmfrJbQdA75PQ7
# 9ARj6e/CVABRoIoqyc54zNXqhwQYs86vSYiv85KZtrPmYQ/ShQDnUBrkG5WdGaG5
# nLGbsQAe79APT0JsyQq87kP6OnGlyE0mpTX9iV28hWIdMtKgK1TtmlfB2/oQzxm3
# i0objwG2J5VT6LaJbVu8aNQj6ItRolb58KaAoNYes7wPD1N1KarqE3fk3oyBIa0H
# EEcRrYc9B9F1vM/zZn4wggawMIIEmKADAgECAhAIrUCyYNKcTJ9ezam9k67ZMA0G
# CSqGSIb3DQEBDAUAMGIxCzAJBgNVBAYTAlVTMRUwEwYDVQQKEwxEaWdpQ2VydCBJ
# bmMxGTAXBgNVBAsTEHd3dy5kaWdpY2VydC5jb20xITAfBgNVBAMTGERpZ2lDZXJ0
# IFRydXN0ZWQgUm9vdCBHNDAeFw0yMTA0MjkwMDAwMDBaFw0zNjA0MjgyMzU5NTla
# MGkxCzAJBgNVBAYTAlVTMRcwFQYDVQQKEw5EaWdpQ2VydCwgSW5jLjFBMD8GA1UE
# AxM4RGlnaUNlcnQgVHJ1c3RlZCBHNCBDb2RlIFNpZ25pbmcgUlNBNDA5NiBTSEEz
# ODQgMjAyMSBDQTEwggIiMA0GCSqGSIb3DQEBAQUAA4ICDwAwggIKAoICAQDVtC9C
# 0CiteLdd1TlZG7GIQvUzjOs9gZdwxbvEhSYwn6SOaNhc9es0JAfhS0/TeEP0F9ce
# 2vnS1WcaUk8OoVf8iJnBkcyBAz5NcCRks43iCH00fUyAVxJrQ5qZ8sU7H/Lvy0da
# E6ZMswEgJfMQ04uy+wjwiuCdCcBlp/qYgEk1hz1RGeiQIXhFLqGfLOEYwhrMxe6T
# SXBCMo/7xuoc82VokaJNTIIRSFJo3hC9FFdd6BgTZcV/sk+FLEikVoQ11vkunKoA
# FdE3/hoGlMJ8yOobMubKwvSnowMOdKWvObarYBLj6Na59zHh3K3kGKDYwSNHR7Oh
# D26jq22YBoMbt2pnLdK9RBqSEIGPsDsJ18ebMlrC/2pgVItJwZPt4bRc4G/rJvmM
# 1bL5OBDm6s6R9b7T+2+TYTRcvJNFKIM2KmYoX7BzzosmJQayg9Rc9hUZTO1i4F4z
# 8ujo7AqnsAMrkbI2eb73rQgedaZlzLvjSFDzd5Ea/ttQokbIYViY9XwCFjyDKK05
# huzUtw1T0PhH5nUwjewwk3YUpltLXXRhTT8SkXbev1jLchApQfDVxW0mdmgRQRNY
# mtwmKwH0iU1Z23jPgUo+QEdfyYFQc4UQIyFZYIpkVMHMIRroOBl8ZhzNeDhFMJlP
# /2NPTLuqDQhTQXxYPUez+rbsjDIJAsxsPAxWEQIDAQABo4IBWTCCAVUwEgYDVR0T
# AQH/BAgwBgEB/wIBADAdBgNVHQ4EFgQUaDfg67Y7+F8Rhvv+YXsIiGX0TkIwHwYD
# VR0jBBgwFoAU7NfjgtJxXWRM3y5nP+e6mK4cD08wDgYDVR0PAQH/BAQDAgGGMBMG
# A1UdJQQMMAoGCCsGAQUFBwMDMHcGCCsGAQUFBwEBBGswaTAkBggrBgEFBQcwAYYY
# aHR0cDovL29jc3AuZGlnaWNlcnQuY29tMEEGCCsGAQUFBzAChjVodHRwOi8vY2Fj
# ZXJ0cy5kaWdpY2VydC5jb20vRGlnaUNlcnRUcnVzdGVkUm9vdEc0LmNydDBDBgNV
# HR8EPDA6MDigNqA0hjJodHRwOi8vY3JsMy5kaWdpY2VydC5jb20vRGlnaUNlcnRU
# cnVzdGVkUm9vdEc0LmNybDAcBgNVHSAEFTATMAcGBWeBDAEDMAgGBmeBDAEEATAN
# BgkqhkiG9w0BAQwFAAOCAgEAOiNEPY0Idu6PvDqZ01bgAhql+Eg08yy25nRm95Ry
# sQDKr2wwJxMSnpBEn0v9nqN8JtU3vDpdSG2V1T9J9Ce7FoFFUP2cvbaF4HZ+N3HL
# IvdaqpDP9ZNq4+sg0dVQeYiaiorBtr2hSBh+3NiAGhEZGM1hmYFW9snjdufE5Btf
# Q/g+lP92OT2e1JnPSt0o618moZVYSNUa/tcnP/2Q0XaG3RywYFzzDaju4ImhvTnh
# OE7abrs2nfvlIVNaw8rpavGiPttDuDPITzgUkpn13c5UbdldAhQfQDN8A+KVssIh
# dXNSy0bYxDQcoqVLjc1vdjcshT8azibpGL6QB7BDf5WIIIJw8MzK7/0pNVwfiThV
# 9zeKiwmhywvpMRr/LhlcOXHhvpynCgbWJme3kuZOX956rEnPLqR0kq3bPKSchh/j
# wVYbKyP/j7XqiHtwa+aguv06P0WmxOgWkVKLQcBIhEuWTatEQOON8BUozu3xGFYH
# Ki8QxAwIZDwzj64ojDzLj4gLDb879M4ee47vtevLt/B3E+bnKD+sEq6lLyJsQfmC
# XBVmzGwOysWGw/YmMwwHS6DTBwJqakAwSEs0qFEgu60bhQjiWQ1tygVQK+pKHJ6l
# /aCnHwZ05/LWUpD9r4VIIflXO7ScA+2GRfS0YW6/aOImYIbqyK+p/pQd52MbOoZW
# eE4wggeHMIIFb6ADAgECAhAG21CGA9CFkw2M081WPYBkMA0GCSqGSIb3DQEBCwUA
# MGkxCzAJBgNVBAYTAlVTMRcwFQYDVQQKEw5EaWdpQ2VydCwgSW5jLjFBMD8GA1UE
# AxM4RGlnaUNlcnQgVHJ1c3RlZCBHNCBDb2RlIFNpZ25pbmcgUlNBNDA5NiBTSEEz
# ODQgMjAyMSBDQTEwHhcNMjYwNTIxMDAwMDAwWhcNMjYxMjE2MjM1OTU5WjCBjzET
# MBEGCysGAQQBgjc8AgEDEwJHQjEdMBsGA1UEDwwUUHJpdmF0ZSBPcmdhbml6YXRp
# b24xETAPBgNVBAUTCDAzNDAxMzIyMQswCQYDVQQGEwJHQjEPMA0GA1UEBxMGTG9u
# ZG9uMRMwEQYDVQQKEwoxRSBMaW1pdGVkMRMwEQYDVQQDEwoxRSBMaW1pdGVkMIIC
# IjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEAirPpuVyu+xle+UTv2mjlbPCH
# 4L/Mo55Rm683xyuXQhEag4ZJmzfqUjC6VsxKKFQ6sqW9ppbuq1fE717qxLT+SGe2
# tLI8Xm0oGV5zfW0dNr+FhSZxQf4gnYKBvEjt7d0RL07u4BBCkscoUWUtqjUEEEZ7
# NzpvE/IuCQK6WqBfsySoQ70ls1GFQ+plIFj4zxWQ2/cgqA5wT4t3fCuuoSNTPyli
# Fux5RuzhyH2q/qEuufGJDPGfF2PJQOVDYssGEG43zEhUEaRDMj9/z1pbrUJx1+Bj
# sh/tiAIjg1Bs5JyKNHLeID1GDlO02DJYUPrzaySOTfcqVYT5YUubWDASc9jscMga
# HdrysyRCuCc15XGzVf2TTZ+AfeLRscQjZqbIlE0WpgeDka/QVMm7fELwd3V3doWW
# VdKrWl3UgesU03FHB8rdr3XB0lFn+gCmGu+WVIAHs2zNR2hrGNcGK8seMYnnVgwh
# /nCbWCf1goXNJmpmz4aGqbYLdjf7vfFQTv4OjBghz+KVrA5G2IpMM0tisgn6JHuC
# LBGvaOj3Ae445obJoTBMnZGQwmB+YOc0wACKX8SJpYZxnOUFlfca9VBWZvIhoQnD
# ruvsVptUWyu84r1HrVdILv4K8hvbmX4yqUNlXDe9zl7eq0b0U67peE81r3Od3bks
# HV7c7RVH/HhbubAFZHkCAwEAAaOCAgIwggH+MB8GA1UdIwQYMBaAFGg34Ou2O/hf
# EYb7/mF7CIhl9E5CMB0GA1UdDgQWBBRXc1LdM5yE382zI946j+W+C+WK+zA9BgNV
# HSAENjA0MDIGBWeBDAEDMCkwJwYIKwYBBQUHAgEWG2h0dHA6Ly93d3cuZGlnaWNl
# cnQuY29tL0NQUzAOBgNVHQ8BAf8EBAMCB4AwEwYDVR0lBAwwCgYIKwYBBQUHAwMw
# gbUGA1UdHwSBrTCBqjBToFGgT4ZNaHR0cDovL2NybDMuZGlnaWNlcnQuY29tL0Rp
# Z2lDZXJ0VHJ1c3RlZEc0Q29kZVNpZ25pbmdSU0E0MDk2U0hBMzg0MjAyMUNBMS5j
# cmwwU6BRoE+GTWh0dHA6Ly9jcmw0LmRpZ2ljZXJ0LmNvbS9EaWdpQ2VydFRydXN0
# ZWRHNENvZGVTaWduaW5nUlNBNDA5NlNIQTM4NDIwMjFDQTEuY3JsMIGUBggrBgEF
# BQcBAQSBhzCBhDAkBggrBgEFBQcwAYYYaHR0cDovL29jc3AuZGlnaWNlcnQuY29t
# MFwGCCsGAQUFBzAChlBodHRwOi8vY2FjZXJ0cy5kaWdpY2VydC5jb20vRGlnaUNl
# cnRUcnVzdGVkRzRDb2RlU2lnbmluZ1JTQTQwOTZTSEEzODQyMDIxQ0ExLmNydDAJ
# BgNVHRMEAjAAMA0GCSqGSIb3DQEBCwUAA4ICAQDP0rwjtdR0/6KiWEzIm8vYlBVS
# Oan+fLFc4rtfjcujZQiblW9KWXPRuvjJaPbjogiE2rJal+lv/8wdgPNb7PWK+CUT
# sCTK8narAQN8Pom9FqA8zKUkkFGbB9Lzv2hWDi6o6R13tc4vn6gsF5iYuTBgO/GG
# Q3Kws3WpzEPIMDqrAssR8hbXfn5jafGM0poY/mmYPtIbyuVrb6eGNsYKpwZFsal+
# 89f+BezjQdL33wJMkMY3O+27QxdSlGnkzxPeeQ/wvGUy1OLfUdAbp81RfbzaTV2k
# GDDoGOkMA2W5Hn6ytekQa0W3EwDYqQOFvjOa6lFZfSm6uOaZR+bWhkuTIOtSjMtb
# sU/MHV5D1Pe+BY+QA2ksx9bJ9hqzd7PTVuG+prI7RLGN4Dm9R3wOLv+wiDLAT0uR
# zZDz4Irwb59gmvFYVkXTt66cWg58kVbehT8TAshr3toiBkguOnKOsrKtrUUJ4p7/
# B4HQ9LS1q9KB8/Ox3d5GywMe6K/nDXG2qxT3AZhvobCrkRfKM/eohyrMdU7JG19C
# VFzv4pO/SlSSyozTy2aGnAh/GF6Zei5TSVrXMr8yCUd1x9izHzChRK71PEH+t677
# VW2SAFdp2ARxBmla7EdsQGcBUsJy1V0vdaD5FP7lRCGz5sI7cFhigR9Rdht538mU
# PkLc8di6KJtOPFL50jGCGr0wghq5AgEBMH0waTELMAkGA1UEBhMCVVMxFzAVBgNV
# BAoTDkRpZ2lDZXJ0LCBJbmMuMUEwPwYDVQQDEzhEaWdpQ2VydCBUcnVzdGVkIEc0
# IENvZGUgU2lnbmluZyBSU0E0MDk2IFNIQTM4NCAyMDIxIENBMQIQBttQhgPQhZMN
# jNPNVj2AZDANBglghkgBZQMEAgEFAKCBmDAZBgkqhkiG9w0BCQMxDAYKKwYBBAGC
# NwIBBDAcBgorBgEEAYI3AgELMQ4wDAYKKwYBBAGCNwIBFTAsBgorBgEEAYI3AgEM
# MR4wHKACgAChFoAUaHR0cHM6Ly93d3cuMWUuY29tLyAwLwYJKoZIhvcNAQkEMSIE
# IOkexVN8eZDypGCkk7WYEiv37TB5PC5BRXjaLjmg45/wMA0GCSqGSIb3DQEBAQUA
# BIICAGLJawGuG3q1r+wXskZsNsMGy/0iUJ+RCIhCGbSl6NdbmG0fzoQ1lYIK7K0v
# 6LdHQ/9qRwCJbG4uHCEHRKu2tIpsur5YEwN6qfXi3UvCPnCpRK5FugkrUlVzyIse
# 45tf3Q170L/GLNUAtrJyayOJMpYVC0Bk/gHFSXp31odrWE+ino3bt2LkrKlwWTs5
# LxHumnL/QVG1waYCjX+G4RIuKOu+8Fn5fg4WJ/5qHyrayn1xuMoQo3NeEB3oXeU1
# rj68vb7f2LpL1O++QT2RVw9fPxQMDFF64Dv+k2XPcRqOsLSy+9mkkCMfnbMWBhHs
# 0vfVgepcvKQrDdukeyqhQGDvCZhkv6H32rpP9jgNV2XO0+rzQ9TwExNy5koup39W
# h3LrAPXJIuz38pSm98eBYHjUer7vD8fZkOQIY5o6bMRYGwLGvI0Sy+IGOKh4vfI6
# M/RGv3qlCq4X2EFThoGH3+XRh5JVtMy02EGcrxHzOHnPShz2nbcP+aOu3qx2rY43
# 2wvJA6tNqmp3KjgadAqT4RRuFgxdn+xfDIsdy78I2hDXZU+H/Csj7ktKKQwY7CYm
# FRT59ldMA6NM43aiC+xDDUTMW7wH4RghTZ3uC0mNHdYswH109L0P/Dt367JI0swu
# g0mUxMZCFeWo4yj8nsHuNsudo7Dtmb6SgEvf8oGihXiQ1S+QoYIXdjCCF3IGCisG
# AQQBgjcDAwExghdiMIIXXgYJKoZIhvcNAQcCoIIXTzCCF0sCAQMxDzANBglghkgB
# ZQMEAgEFADB3BgsqhkiG9w0BCRABBKBoBGYwZAIBAQYJYIZIAYb9bAcBMDEwDQYJ
# YIZIAWUDBAIBBQAEIIU4f5RzqTFHDubcSwU+QlwCmmj4yozL+UkklHf6EqhTAhAQ
# JEd3cx6Qx+rpPqw9B1vMGA8yMDI2MDUyMjA4MTczMlqgghM6MIIG7TCCBNWgAwIB
# AgIQCoDvGEuN8QWC0cR2p5V0aDANBgkqhkiG9w0BAQsFADBpMQswCQYDVQQGEwJV
# UzEXMBUGA1UEChMORGlnaUNlcnQsIEluYy4xQTA/BgNVBAMTOERpZ2lDZXJ0IFRy
# dXN0ZWQgRzQgVGltZVN0YW1waW5nIFJTQTQwOTYgU0hBMjU2IDIwMjUgQ0ExMB4X
# DTI1MDYwNDAwMDAwMFoXDTM2MDkwMzIzNTk1OVowYzELMAkGA1UEBhMCVVMxFzAV
# BgNVBAoTDkRpZ2lDZXJ0LCBJbmMuMTswOQYDVQQDEzJEaWdpQ2VydCBTSEEyNTYg
# UlNBNDA5NiBUaW1lc3RhbXAgUmVzcG9uZGVyIDIwMjUgMTCCAiIwDQYJKoZIhvcN
# AQEBBQADggIPADCCAgoCggIBANBGrC0Sxp7Q6q5gVrMrV7pvUf+GcAoB38o3zBlC
# MGMyqJnfFNZx+wvA69HFTBdwbHwBSOeLpvPnZ8ZN+vo8dE2/pPvOx/Vj8TchTySA
# 2R4QKpVD7dvNZh6wW2R6kSu9RJt/4QhguSssp3qome7MrxVyfQO9sMx6ZAWjFDYO
# zDi8SOhPUWlLnh00Cll8pjrUcCV3K3E0zz09ldQ//nBZZREr4h/GI6Dxb2UoyrN0
# ijtUDVHRXdmncOOMA3CoB/iUSROUINDT98oksouTMYFOnHoRh6+86Ltc5zjPKHW5
# KqCvpSduSwhwUmotuQhcg9tw2YD3w6ySSSu+3qU8DD+nigNJFmt6LAHvH3KSuNLo
# ZLc1Hf2JNMVL4Q1OpbybpMe46YceNA0LfNsnqcnpJeItK/DhKbPxTTuGoX7wJNdo
# RORVbPR1VVnDuSeHVZlc4seAO+6d2sC26/PQPdP51ho1zBp+xUIZkpSFA8vWdoUo
# HLWnqWU3dCCyFG1roSrgHjSHlq8xymLnjCbSLZ49kPmk8iyyizNDIXj//cOgrY7r
# lRyTlaCCfw7aSUROwnu7zER6EaJ+AliL7ojTdS5PWPsWeupWs7NpChUk555K096V
# 1hE0yZIXe+giAwW00aHzrDchIc2bQhpp0IoKRR7YufAkprxMiXAJQ1XCmnCfgPf8
# +3mnAgMBAAGjggGVMIIBkTAMBgNVHRMBAf8EAjAAMB0GA1UdDgQWBBTkO/zyMe39
# /dfzkXFjGVBDz2GM6DAfBgNVHSMEGDAWgBTvb1NK6eQGfHrK4pBW9i/USezLTjAO
# BgNVHQ8BAf8EBAMCB4AwFgYDVR0lAQH/BAwwCgYIKwYBBQUHAwgwgZUGCCsGAQUF
# BwEBBIGIMIGFMCQGCCsGAQUFBzABhhhodHRwOi8vb2NzcC5kaWdpY2VydC5jb20w
# XQYIKwYBBQUHMAKGUWh0dHA6Ly9jYWNlcnRzLmRpZ2ljZXJ0LmNvbS9EaWdpQ2Vy
# dFRydXN0ZWRHNFRpbWVTdGFtcGluZ1JTQTQwOTZTSEEyNTYyMDI1Q0ExLmNydDBf
# BgNVHR8EWDBWMFSgUqBQhk5odHRwOi8vY3JsMy5kaWdpY2VydC5jb20vRGlnaUNl
# cnRUcnVzdGVkRzRUaW1lU3RhbXBpbmdSU0E0MDk2U0hBMjU2MjAyNUNBMS5jcmww
# IAYDVR0gBBkwFzAIBgZngQwBBAIwCwYJYIZIAYb9bAcBMA0GCSqGSIb3DQEBCwUA
# A4ICAQBlKq3xHCcEua5gQezRCESeY0ByIfjk9iJP2zWLpQq1b4URGnwWBdEZD9gB
# q9fNaNmFj6Eh8/YmRDfxT7C0k8FUFqNh+tshgb4O6Lgjg8K8elC4+oWCqnU/ML9l
# Ffim8/9yJmZSe2F8AQ/UdKFOtj7YMTmqPO9mzskgiC3QYIUP2S3HQvHG1FDu+WUq
# W4daIqToXFE/JQ/EABgfZXLWU0ziTN6R3ygQBHMUBaB5bdrPbF6MRYs03h4obEMn
# xYOX8VBRKe1uNnzQVTeLni2nHkX/QqvXnNb+YkDFkxUGtMTaiLR9wjxUxu2hECZp
# qyU1d0IbX6Wq8/gVutDojBIFeRlqAcuEVT0cKsb+zJNEsuEB7O7/cuvTQasnM9AW
# cIQfVjnzrvwiCZ85EE8LUkqRhoS3Y50OHgaY7T/lwd6UArb+BOVAkg2oOvol/DJg
# ddJ35XTxfUlQ+8Hggt8l2Yv7roancJIFcbojBcxlRcGG0LIhp6GvReQGgMgYxQbV
# 1S3CrWqZzBt1R9xJgKf47CdxVRd/ndUlQ05oxYy2zRWVFjF7mcr4C34Mj3ocCVcc
# AvlKV9jEnstrniLvUxxVZE/rptb7IRE2lskKPIJgbaP5t2nGj/ULLi49xTcBZU8a
# tufk+EMF/cWuiC7POGT75qaL6vdCvHlshtjdNXOCIUjsarfNZzCCBrQwggScoAMC
# AQICEA3HrFcF/yGZLkBDIgw6SYYwDQYJKoZIhvcNAQELBQAwYjELMAkGA1UEBhMC
# VVMxFTATBgNVBAoTDERpZ2lDZXJ0IEluYzEZMBcGA1UECxMQd3d3LmRpZ2ljZXJ0
# LmNvbTEhMB8GA1UEAxMYRGlnaUNlcnQgVHJ1c3RlZCBSb290IEc0MB4XDTI1MDUw
# NzAwMDAwMFoXDTM4MDExNDIzNTk1OVowaTELMAkGA1UEBhMCVVMxFzAVBgNVBAoT
# DkRpZ2lDZXJ0LCBJbmMuMUEwPwYDVQQDEzhEaWdpQ2VydCBUcnVzdGVkIEc0IFRp
# bWVTdGFtcGluZyBSU0E0MDk2IFNIQTI1NiAyMDI1IENBMTCCAiIwDQYJKoZIhvcN
# AQEBBQADggIPADCCAgoCggIBALR4MdMKmEFyvjxGwBysddujRmh0tFEXnU2tjQ2U
# tZmWgyxU7UNqEY81FzJsQqr5G7A6c+Gh/qm8Xi4aPCOo2N8S9SLrC6Kbltqn7SWC
# WgzbNfiR+2fkHUiljNOqnIVD/gG3SYDEAd4dg2dDGpeZGKe+42DFUF0mR/vtLa4+
# gKPsYfwEu7EEbkC9+0F2w4QJLVSTEG8yAR2CQWIM1iI5PHg62IVwxKSpO0XaF9DP
# fNBKS7Zazch8NF5vp7eaZ2CVNxpqumzTCNSOxm+SAWSuIr21Qomb+zzQWKhxKTVV
# gtmUPAW35xUUFREmDrMxSNlr/NsJyUXzdtFUUt4aS4CEeIY8y9IaaGBpPNXKFifi
# nT7zL2gdFpBP9qh8SdLnEut/GcalNeJQ55IuwnKCgs+nrpuQNfVmUB5KlCX3ZA4x
# 5HHKS+rqBvKWxdCyQEEGcbLe1b8Aw4wJkhU1JrPsFfxW1gaou30yZ46t4Y9F20HH
# fIY4/6vHespYMQmUiote8ladjS/nJ0+k6MvqzfpzPDOy5y6gqztiT96Fv/9bH7mQ
# yogxG9QEPHrPV6/7umw052AkyiLA6tQbZl1KhBtTasySkuJDpsZGKdlsjg4u70Ew
# gWbVRSX1Wd4+zoFpp4Ra+MlKM2baoD6x0VR4RjSpWM8o5a6D8bpfm4CLKczsG7Zr
# IGNTAgMBAAGjggFdMIIBWTASBgNVHRMBAf8ECDAGAQH/AgEAMB0GA1UdDgQWBBTv
# b1NK6eQGfHrK4pBW9i/USezLTjAfBgNVHSMEGDAWgBTs1+OC0nFdZEzfLmc/57qY
# rhwPTzAOBgNVHQ8BAf8EBAMCAYYwEwYDVR0lBAwwCgYIKwYBBQUHAwgwdwYIKwYB
# BQUHAQEEazBpMCQGCCsGAQUFBzABhhhodHRwOi8vb2NzcC5kaWdpY2VydC5jb20w
# QQYIKwYBBQUHMAKGNWh0dHA6Ly9jYWNlcnRzLmRpZ2ljZXJ0LmNvbS9EaWdpQ2Vy
# dFRydXN0ZWRSb290RzQuY3J0MEMGA1UdHwQ8MDowOKA2oDSGMmh0dHA6Ly9jcmwz
# LmRpZ2ljZXJ0LmNvbS9EaWdpQ2VydFRydXN0ZWRSb290RzQuY3JsMCAGA1UdIAQZ
# MBcwCAYGZ4EMAQQCMAsGCWCGSAGG/WwHATANBgkqhkiG9w0BAQsFAAOCAgEAF877
# FoAc/gc9EXZxML2+C8i1NKZ/zdCHxYgaMH9Pw5tcBnPw6O6FTGNpoV2V4wzSUGvI
# 9NAzaoQk97frPBtIj+ZLzdp+yXdhOP4hCFATuNT+ReOPK0mCefSG+tXqGpYZ3ess
# BS3q8nL2UwM+NMvEuBd/2vmdYxDCvwzJv2sRUoKEfJ+nN57mQfQXwcAEGCvRR2qK
# tntujB71WPYAgwPyWLKu6RnaID/B0ba2H3LUiwDRAXx1Neq9ydOal95CHfmTnM4I
# +ZI2rVQfjXQA1WSjjf4J2a7jLzWGNqNX+DF0SQzHU0pTi4dBwp9nEC8EAqoxW6q1
# 7r0z0noDjs6+BFo+z7bKSBwZXTRNivYuve3L2oiKNqetRHdqfMTCW/NmKLJ9M+Mt
# ucVGyOxiDf06VXxyKkOirv6o02OoXN4bFzK0vlNMsvhlqgF2puE6FndlENSmE+9J
# GYxOGLS/D284NHNboDGcmWXfwXRy4kbu4QFhOm0xJuF2EZAOk5eCkhSxZON3rGlH
# qhpB/8MluDezooIs8CVnrpHMiD2wL40mm53+/j7tFaxYKIqL0Q4ssd8xHZnIn/7G
# ELH3IdvG2XlM9q7WP/UwgOkw/HQtyRN62JK4S1C8uw3PdBunvAZapsiI5YKdvlar
# Evf8EA+8hcpSM9LHJmyrxaFtoza2zNaQ9k+5t1wwggWNMIIEdaADAgECAhAOmxiO
# +dAt5+/bUOIIQBhaMA0GCSqGSIb3DQEBDAUAMGUxCzAJBgNVBAYTAlVTMRUwEwYD
# VQQKEwxEaWdpQ2VydCBJbmMxGTAXBgNVBAsTEHd3dy5kaWdpY2VydC5jb20xJDAi
# BgNVBAMTG0RpZ2lDZXJ0IEFzc3VyZWQgSUQgUm9vdCBDQTAeFw0yMjA4MDEwMDAw
# MDBaFw0zMTExMDkyMzU5NTlaMGIxCzAJBgNVBAYTAlVTMRUwEwYDVQQKEwxEaWdp
# Q2VydCBJbmMxGTAXBgNVBAsTEHd3dy5kaWdpY2VydC5jb20xITAfBgNVBAMTGERp
# Z2lDZXJ0IFRydXN0ZWQgUm9vdCBHNDCCAiIwDQYJKoZIhvcNAQEBBQADggIPADCC
# AgoCggIBAL/mkHNo3rvkXUo8MCIwaTPswqclLskhPfKK2FnC4SmnPVirdprNrnsb
# hA3EMB/zG6Q4FutWxpdtHauyefLKEdLkX9YFPFIPUh/GnhWlfr6fqVcWWVVyr2iT
# cMKyunWZanMylNEQRBAu34LzB4TmdDttceItDBvuINXJIB1jKS3O7F5OyJP4IWGb
# NOsFxl7sWxq868nPzaw0QF+xembud8hIqGZXV59UWI4MK7dPpzDZVu7Ke13jrclP
# XuU15zHL2pNe3I6PgNq2kZhAkHnDeMe2scS1ahg4AxCN2NQ3pC4FfYj1gj4QkXCr
# VYJBMtfbBHMqbpEBfCFM1LyuGwN1XXhm2ToxRJozQL8I11pJpMLmqaBn3aQnvKFP
# ObURWBf3JFxGj2T3wWmIdph2PVldQnaHiZdpekjw4KISG2aadMreSx7nDmOu5tTv
# kpI6nj3cAORFJYm2mkQZK37AlLTSYW3rM9nF30sEAMx9HJXDj/chsrIRt7t/8tWM
# cCxBYKqxYxhElRp2Yn72gLD76GSmM9GJB+G9t+ZDpBi4pncB4Q+UDCEdslQpJYls
# 5Q5SUUd0viastkF13nqsX40/ybzTQRESW+UQUOsxxcpyFiIJ33xMdT9j7CFfxCBR
# a2+xq4aLT8LWRV+dIPyhHsXAj6KxfgommfXkaS+YHS312amyHeUbAgMBAAGjggE6
# MIIBNjAPBgNVHRMBAf8EBTADAQH/MB0GA1UdDgQWBBTs1+OC0nFdZEzfLmc/57qY
# rhwPTzAfBgNVHSMEGDAWgBRF66Kv9JLLgjEtUYunpyGd823IDzAOBgNVHQ8BAf8E
# BAMCAYYweQYIKwYBBQUHAQEEbTBrMCQGCCsGAQUFBzABhhhodHRwOi8vb2NzcC5k
# aWdpY2VydC5jb20wQwYIKwYBBQUHMAKGN2h0dHA6Ly9jYWNlcnRzLmRpZ2ljZXJ0
# LmNvbS9EaWdpQ2VydEFzc3VyZWRJRFJvb3RDQS5jcnQwRQYDVR0fBD4wPDA6oDig
# NoY0aHR0cDovL2NybDMuZGlnaWNlcnQuY29tL0RpZ2lDZXJ0QXNzdXJlZElEUm9v
# dENBLmNybDARBgNVHSAECjAIMAYGBFUdIAAwDQYJKoZIhvcNAQEMBQADggEBAHCg
# v0NcVec4X6CjdBs9thbX979XB72arKGHLOyFXqkauyL4hxppVCLtpIh3bb0aFPQT
# SnovLbc47/T/gLn4offyct4kvFIDyE7QKt76LVbP+fT3rDB6mouyXtTP0UNEm0Mh
# 65ZyoUi0mcudT6cGAxN3J0TU53/oWajwvy8LpunyNDzs9wPHh6jSTEAZNUZqaVSw
# uKFWjuyk1T3osdz9HNj0d1pcVIxv76FQPfx2CWiEn2/K2yCNNWAcAgPLILCsWKAO
# QGPFmCLBsln1VWvPJ6tsds5vIy30fnFqI2si/xK4VC0nftg62fC2h5b9W9FcrBjD
# TZ9ztwGpn1eqXijiuZQxggN8MIIDeAIBATB9MGkxCzAJBgNVBAYTAlVTMRcwFQYD
# VQQKEw5EaWdpQ2VydCwgSW5jLjFBMD8GA1UEAxM4RGlnaUNlcnQgVHJ1c3RlZCBH
# NCBUaW1lU3RhbXBpbmcgUlNBNDA5NiBTSEEyNTYgMjAyNSBDQTECEAqA7xhLjfEF
# gtHEdqeVdGgwDQYJYIZIAWUDBAIBBQCggdEwGgYJKoZIhvcNAQkDMQ0GCyqGSIb3
# DQEJEAEEMBwGCSqGSIb3DQEJBTEPFw0yNjA1MjIwODE3MzJaMCsGCyqGSIb3DQEJ
# EAIMMRwwGjAYMBYEFN1iMKyGCi0wa9o4sWh5UjAH+0F+MC8GCSqGSIb3DQEJBDEi
# BCChcNHFR+ngIT0xejPHVSsakEal/nfuXeA5WsamXY/+mjA3BgsqhkiG9w0BCRAC
# LzEoMCYwJDAiBCBKoD+iLNdchMVck4+CjmdrnK7Ksz/jbSaaozTxRhEKMzANBgkq
# hkiG9w0BAQEFAASCAgDF4e2ZP6RMizIQSDuMEuL1lsyTRWZSws1/+HWlPlpgc8kH
# CAsr2hy6PHWwHoyyiwzYHZ0sx7lBa7i7IBno0HajyUrJl8/FHNlFNc4gXimvuGZ0
# ZcWfoaBiofI/9O0I2QFVj8eC5vSvlDggVIhGyWBifh0ayQfLm6KOhuomWflbBQxQ
# h43z9LQ6mq4Z2G3QzdKx8nrrw5/4YdG2JsuT2zwsip+6VqfeUhUJhaA+STZxdgPp
# qExm4IPxwdxK9gD0SX145V/TDtdGVdRVd2cVfo2e36oElI2+/LmiIERMhc9/uM6I
# 7QKw+gIawbhlyzWHnNZz4qZ3aCu+jDoHt+39XYUAfQi+OUqA+LBwHVqhyNvgbogf
# gQ0SnCdz45DY1/ptYF0S+Vi/1pwlULmE6uE8irL2nUOca7yGr6fsyQHDJbqxEjHO
# mP5dudQ36aDTYnkiQVqLRcU0Z9bPuHNb//fF5TlW+yDXNBsGz3sBAbCBs2qHghpI
# /9j5Iog+OoWaXuFNFt48reKT6F0ThGfpD56LV+OLhYiFFTFXphyH5B7mR6XxxPX4
# ucRw53c4NiNBOvpufTSutcsMMSoy/3MC8pePJY6429ON+sotImCPJMYu/L4QAImj
# FepjcwemfEiWMVCFmy9lGmHGYsucpjfDzPEGDghLuamygCa0VAVn8DHFwBKMxg==
# SIG # End signature block
