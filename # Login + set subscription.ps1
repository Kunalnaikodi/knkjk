$deny = @{
    Name = 'APSQIAC00EAKV03'
    ServiceName = 'APSQIAC00EAKV03'
    ResourceGroupName = 'APSQIAC00ERSG01'
    PrivateLinkResourceType = 'Microsoft.KeyVault/vaults'
}
Deny-AzPrivateEndpointConnection  @deny
 
 
$approve = @{
    Name = 'APSQIAC00EAKV03'
    ServiceName = 'APSQIAC00EAKV03'
    ResourceGroupName = 'APSQIAC00ERSG01'
    PrivateLinkResourceType = 'Microsoft.KeyVault/vaults'
}
Approve-AzPrivateEndpointConnection @approve