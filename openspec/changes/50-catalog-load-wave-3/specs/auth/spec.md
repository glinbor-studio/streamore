# Auth

## Requirement: opening without waiting for the provider

With a stored Xtream account the app SHALL open the home shell without
waiting for the provider, and check the account afterwards. Only
rejected credentials or an expired account SHALL lead to sign-in, with
the reason. Any other failure SHALL keep the session.

### Scenario: provider unreachable

- **WHEN** the app opens and the provider does not answer
- **THEN** the user stays in the app

### Scenario: expired account

- **WHEN** the check says the account has expired
- **THEN** sign-in is shown saying the account expired or is disabled
