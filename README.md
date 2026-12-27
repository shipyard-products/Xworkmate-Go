# XWorkmate Go

iOS and Android client for XWorkmate remote workspaces.

[Mobile architecture](docs/xworkmate-mobile-whitepaper.md) · [Implementation and acceptance tasks](docs/xworkmate-mobile-minimum-tasks.md)

## First engineering build

- Remote DSH sessions with host-authoritative history, live updates, reconnect, cold-start reattachment, workflow-member progress, approvals, questions, send and stop. Hosts requiring sealed v2 event frames are currently incompatible.
- Accounts browser login using the existing loopback exchange. Verify browser return on each physical platform before release.
- Scan XWorkmate host metadata, enter a separately provisioned device credential, and validate session access before saving. Accounts QR sign-in has a mobile approval flow that requires the paired Accounts device-authorization endpoint and an initiating desktop or browser session. Xconnect-one invitation redemption and room-level AgentTeams controls are tracked in the task plan.

## Development

Run `flutter pub get` and `flutter test test/mobile` from the repository root. The mobile client inherits its XWorkmate application identifiers pending dedicated signing enrollment.

## Provenance

The initial source snapshot derives from XWorkmate at `1ffba980568d0605b53088018361b45e6b7fd660`. See [LICENSE](LICENSE) and [LICENSE-MITNC-1.0](LICENSE-MITNC-1.0). The mobile experience references [dsh-Go](https://github.com/ccch1mneyyy/dsh-Go/tree/2fd1604) for interaction design.
