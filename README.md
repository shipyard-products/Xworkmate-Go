# XWorkmate Go

iOS and Android client for XWorkmate remote workspaces.

[Mobile architecture](docs/xworkmate-mobile-whitepaper.md) · [Implementation and acceptance tasks](docs/xworkmate-mobile-minimum-tasks.md)

## Development

Run `flutter pub get` and `flutter test test/mobile` from the repository root. The mobile client inherits its XWorkmate application identifiers pending dedicated signing enrollment.

## Provenance

The initial source snapshot derives from XWorkmate at `1ffba980568d0605b53088018361b45e6b7fd660`. See [LICENSE](LICENSE) and [LICENSE-MITNC-1.0](LICENSE-MITNC-1.0). The mobile experience references [dsh-Go](https://github.com/ccch1mneyyy/dsh-Go/tree/2fd1604) for interaction design.
