# Auth

## Requirement: opening without waiting for the provider

With a stored Xtream account the app SHALL open the home shell without
waiting for the provider, and check the account afterwards. Only
rejected credentials or an expired account, confirmed by a second check
a few seconds later, SHALL lead to sign-in, with the reason. Any other
failure SHALL keep the session.

### Scenario: one wrong rejection

- **WHEN** the first check is rejected and the second is accepted
- **THEN** the user stays in the app

### Scenario: provider unreachable

- **WHEN** the app opens and the provider does not answer
- **THEN** the user stays in the app

### Scenario: expired account

- **WHEN** both checks say the account has expired
- **THEN** sign-in is shown saying the account expired or is disabled
