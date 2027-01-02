# Munshi AI draft conversation setup

The mobile purchase/sale draft chat calls the authenticated `POST /munshi/entry-draft`
endpoint. The endpoint verifies the Paddy bearer session and confirms that the
requested workspace belongs to that session before contacting an AI provider.

## Configure one provider on the private API server

Set these environment variables for the API process only:

- `PADDY_AI_PROVIDER`: `gemini`, `openai`, or `openai_compatible`.
- `PADDY_AI_API_KEY`: provider API key.
- `PADDY_AI_MODEL`: exact model identifier enabled for the selected account.
- `PADDY_AI_BASE_URL`: required for `openai_compatible`; HTTPS endpoint root.
  It is optional for `openai` and ignored for `gemini`.

Example (values are placeholders; do not commit real credentials):

```ini
PADDY_AI_PROVIDER=gemini
PADDY_AI_API_KEY=<server-side-secret>
PADDY_AI_MODEL=<your-enabled-gemini-model>
```

Restart the API process after changing configuration. Never put provider keys
in Flutter build arguments, mobile secure storage, GitHub source, or logs.
The provider is deliberately not assumed: the deployment administrator selects
and configures the provider.

## Draft safety

- Chat messages are sent to the selected cloud provider. This means the user's
  spoken/text entry details leave the LAN for inference; tell users before
  enabling a cloud provider.
- The endpoint does not write purchases, sales, payments, or stock.
- The model returns a structured proposal and missing-field list only.
- The user must review the populated form and press the existing Save action.
- If the provider is not configured or unavailable, the endpoint fails closed
  with HTTP 503; it does not pretend that AI parsing succeeded.
- Only the latest 16 conversation messages are sent on each request.

## Current limitations

This is the first provider-backed draft slice. Admin-facing provider setup,
per-workspace provider policy, usage limits, request throttling, and end-to-end
mobile acceptance remain to be implemented before release. The current
OpenAI-compatible adapter requires an HTTPS base URL.
