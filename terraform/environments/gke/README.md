# GKE reference

Infrastructure for `environments/reference/staging`: the testbed's staging
root (GKE, Cloud SQL, Secret Manager, validation storage), built from the
testbed's modules pinned by commit in `main.tf`. Own VPC and
`dep-dlm-reference-*` names, beside the testbed's staging in the same project
([ADR-002](../../../docs/adrs/adr-002-infrastructure-modules-stay-in-the-testbed.md)).

```bash
make gke-certs
make tf-init TF_ENV=gke && make tf-plan TF_ENV=gke && make tf-apply TF_ENV=gke
make gke-kubeconfig
make bootstrap ENV=reference/staging ARGS=--install-argocd
make gke-e2e
make tf-destroy TF_ENV=gke
```

CI: `.github/workflows/gke-reference.yml`. After a fresh apply, copy
`eso_service_account_email`, `secret_ids` and the Gateway address name into
`environments/reference/staging/` (`env.yaml`, `values.yaml`). The database
hosts need no copying: `module.secrets` writes them into the secrets
(`server.cfg`, `fts3config`), and the testbed's E2E reads
`rucio_database_private_ip` itself.

Using this root for your own infrastructure: see the main README,
[Provisioning your own infrastructure](../../../README.md#provisioning-your-own-infrastructure).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.7 |
| <a name="requirement_google"></a> [google](#requirement\_google) | ~> 5.0 |
| <a name="requirement_http"></a> [http](#requirement\_http) | ~> 3.4 |
| <a name="requirement_random"></a> [random](#requirement\_random) | ~> 3.6 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_google"></a> [google](#provider\_google) | 5.45.2 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_fts_database"></a> [fts\_database](#module\_fts\_database) | git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/database-mysql | 65d026189fb6c2475a44d751b03d54821e2dffa3 |
| <a name="module_kubernetes"></a> [kubernetes](#module\_kubernetes) | git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/kubernetes | 65d026189fb6c2475a44d751b03d54821e2dffa3 |
| <a name="module_networking"></a> [networking](#module\_networking) | git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/networking | 65d026189fb6c2475a44d751b03d54821e2dffa3 |
| <a name="module_rucio_database"></a> [rucio\_database](#module\_rucio\_database) | git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/database-postgres | 65d026189fb6c2475a44d751b03d54821e2dffa3 |
| <a name="module_secrets"></a> [secrets](#module\_secrets) | git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/secrets | 65d026189fb6c2475a44d751b03d54821e2dffa3 |
| <a name="module_validation_storage"></a> [validation\_storage](#module\_validation\_storage) | git::https://github.com/RI-SCALE/dep-dlm-testbed.git//deploy/terraform/modules/validation-storage | 65d026189fb6c2475a44d751b03d54821e2dffa3 |

## Resources

| Name | Type |
| ---- | ---- |
| [google_dns_managed_zone.internal](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/dns_managed_zone) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_bootstrap_userpass_pwd"></a> [bootstrap\_userpass\_pwd](#input\_bootstrap\_userpass\_pwd) | Bootstrap ddmlab userpass password ([client]/[bootstrap] in rucio.cfg) | `string` | n/a | yes |
| <a name="input_oidc_client_id"></a> [oidc\_client\_id](#input\_oidc\_client\_id) | Rucio/FTS OIDC client ID | `string` | n/a | yes |
| <a name="input_oidc_client_secret"></a> [oidc\_client\_secret](#input\_oidc\_client\_secret) | Rucio/FTS OIDC client secret | `string` | n/a | yes |
| <a name="input_oidc_issuer"></a> [oidc\_issuer](#input\_oidc\_issuer) | OIDC issuer URL | `string` | n/a | yes |
| <a name="input_oidc_issuer_name"></a> [oidc\_issuer\_name](#input\_oidc\_issuer\_name) | Short label for oidc\_issuer (egi-checkin-dev, lsaai-dev) | `string` | n/a | yes |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | GCP project (testbed bootstrap output project\_ids.staging) | `string` | n/a | yes |
| <a name="input_region"></a> [region](#input\_region) | GCP region (testbed bootstrap output regions.staging) | `string` | n/a | yes |
| <a name="input_scope_profile"></a> [scope\_profile](#input\_scope\_profile) | IdP profile: egi-dev or ls-aai-dev | `string` | n/a | yes |
| <a name="input_userpass_password"></a> [userpass\_password](#input\_userpass\_password) | ddmlab password in userpass-client.cfg (E2E container) | `string` | n/a | yes |
| <a name="input_deletion_protection"></a> [deletion\_protection](#input\_deletion\_protection) | Off: the reference is torn down freely | `bool` | `false` | no |
| <a name="input_environment"></a> [environment](#input\_environment) | Name prefix dep-dlm-<environment>; keeps resources apart from the testbed's staging | `string` | `"reference"` | no |
| <a name="input_oidc_expected_audience"></a> [oidc\_expected\_audience](#input\_oidc\_expected\_audience) | rucio.cfg [oidc] expected\_audience | `string` | `"https://fts.example.org/"` | no |
| <a name="input_oidc_expected_scope"></a> [oidc\_expected\_scope](#input\_oidc\_expected\_scope) | Passed to module.secrets | `string` | `"openid offline_access storage.read:/ storage.modify:/"` | no |
| <a name="input_reporter_rucio"></a> [reporter\_rucio](#input\_reporter\_rucio) | Usage reporter's Rucio OIDC client (non-secret) | <pre>object({<br/>    token_url = string<br/>    client_id = string<br/>    scope     = string<br/>    resource  = string<br/>  })</pre> | <pre>{<br/>  "client_id": "",<br/>  "resource": "",<br/>  "scope": "",<br/>  "token_url": ""<br/>}</pre> | no |
| <a name="input_reporter_rucio_client_secret"></a> [reporter\_rucio\_client\_secret](#input\_reporter\_rucio\_client\_secret) | Usage reporter's client\_credentials secret | `string` | `""` | no |
| <a name="input_teapot_audiences"></a> [teapot\_audiences](#input\_teapot\_audiences) | Teapot audience restriction list (LS AAI only) | `list(string)` | `[]` | no |
| <a name="input_teapot_extra_subs"></a> [teapot\_extra\_subs](#input\_teapot\_extra\_subs) | Subs mapped to the local teapot user | `list(string)` | `[]` | no |
| <a name="input_teapot_idp_name"></a> [teapot\_idp\_name](#input\_teapot\_idp\_name) | IdP display name for Teapot's storage area | `string` | `"egi"` | no |
| <a name="input_token_mode"></a> [token\_mode](#input\_token\_mode) | managed \| unmanaged | `string` | `"managed"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_cluster_location"></a> [cluster\_location](#output\_cluster\_location) | n/a |
| <a name="output_cluster_name"></a> [cluster\_name](#output\_cluster\_name) | n/a |
| <a name="output_eso_service_account_email"></a> [eso\_service\_account\_email](#output\_eso\_service\_account\_email) | env.yaml eso.gcpServiceAccount |
| <a name="output_fts_database_private_ip"></a> [fts\_database\_private\_ip](#output\_fts\_database\_private\_ip) | n/a |
| <a name="output_fts_db_password"></a> [fts\_db\_password](#output\_fts\_db\_password) | n/a |
| <a name="output_fts_public_hostname"></a> [fts\_public\_hostname](#output\_fts\_public\_hostname) | n/a |
| <a name="output_gateway_static_ip"></a> [gateway\_static\_ip](#output\_gateway\_static\_ip) | n/a |
| <a name="output_project_id"></a> [project\_id](#output\_project\_id) | n/a |
| <a name="output_rucio_database_private_ip"></a> [rucio\_database\_private\_ip](#output\_rucio\_database\_private\_ip) | Read by the testbed's E2E (RUCIO\_DB\_HOST, subject-token seeding) |
| <a name="output_rucio_db_password"></a> [rucio\_db\_password](#output\_rucio\_db\_password) | n/a |
| <a name="output_rucio_public_hostname"></a> [rucio\_public\_hostname](#output\_rucio\_public\_hostname) | n/a |
| <a name="output_secret_ids"></a> [secret\_ids](#output\_secret\_ids) | values.yaml secrets.configKey / certsKey |
| <a name="output_validation_storage_hostname"></a> [validation\_storage\_hostname](#output\_validation\_storage\_hostname) | n/a |
| <a name="output_validation_storage_ip"></a> [validation\_storage\_ip](#output\_validation\_storage\_ip) | n/a |
| <a name="output_validation_storage_teapot1_pfn_root"></a> [validation\_storage\_teapot1\_pfn\_root](#output\_validation\_storage\_teapot1\_pfn\_root) | n/a |
| <a name="output_validation_storage_teapot2_pfn_root"></a> [validation\_storage\_teapot2\_pfn\_root](#output\_validation\_storage\_teapot2\_pfn\_root) | n/a |
| <a name="output_validation_storage_xrd3_pfn_root"></a> [validation\_storage\_xrd3\_pfn\_root](#output\_validation\_storage\_xrd3\_pfn\_root) | n/a |
| <a name="output_validation_storage_xrd4_pfn_root"></a> [validation\_storage\_xrd4\_pfn\_root](#output\_validation\_storage\_xrd4\_pfn\_root) | n/a |
<!-- END_TF_DOCS -->
