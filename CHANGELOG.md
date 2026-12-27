# Changelog

## [0.15.1](https://github.com/descope/descope-swift/compare/0.15.0...0.15.1) (2026-12-24)


### Bug Fixes

* support building for iOS with older Xcode versions ([#179](https://github.com/descope/descope-swift/issues/179)) ([6be53a1](https://github.com/descope/descope-swift/commit/6be53a1e5bc2da5741335138508d014b481c088d))

## [0.15.0](https://github.com/descope/descope-swift/compare/0.14.0...0.15.0) (2026-12-24)


### Features

* add wallet APIs and present wallet requests from flows ([#168](https://github.com/descope/descope-swift/issues/168)) ([ed1caa4](https://github.com/descope/descope-swift/commit/ed1caa4620e28fa8be9262b69b1805634e0cfa2d))


### Bug Fixes

* **flows:** only exchange bridge messages with the flow page's origin ([#176](https://github.com/descope/descope-swift/issues/176)) ([5723530](https://github.com/descope/descope-swift/commit/57235305745e64fb2ca1f6abe66ee888c1466d5e))
* **oauth:** report unknown Sign in with Apple errors as failures instead of cancellations ([#177](https://github.com/descope/descope-swift/issues/177)) ([df2cf46](https://github.com/descope/descope-swift/commit/df2cf46efd14884c76ca7559857702e57bb424df))
* report unknown flow bridge requests back to the flow instead of failing it ([#172](https://github.com/descope/descope-swift/issues/172)) ([d427752](https://github.com/descope/descope-swift/commit/d42775232aad6cb2a6d1018d20ffb6cdec194789))

## [0.14.0](https://github.com/descope/descope-swift/compare/0.13.0...0.14.0) (2026-12-05)


### Features

* send x-descope-protocol-version 2 to support ML-DSA session tokens ([#169](https://github.com/descope/descope-swift/issues/169)) ([284a189](https://github.com/descope/descope-swift/commit/284a1896c9ce98bcd084798fa5619d0bef2ccf05))

## [0.13.0](https://github.com/descope/descope-swift/compare/0.12.0...0.13.0) (2026-11-26)


### Features

* **passkeys:** send authenticatorAttachment and add isExternalPasskey to AuthenticationResponse ([#166](https://github.com/descope/descope-swift/issues/166)) ([1cbd5d0](https://github.com/descope/descope-swift/commit/1cbd5d018fdc388fe77f2030c8e7e242d05e924a))
* **push:** parse CIBA and push sign-in notifications, enroll device tokens ([#165](https://github.com/descope/descope-swift/issues/165)) ([1542775](https://github.com/descope/descope-swift/commit/1542775cda3aa2b3d396259578b1d26b9a0df935))


### Bug Fixes

* **webauth:** resume web authentication continuation only once ([#162](https://github.com/descope/descope-swift/issues/162)) ([e1a45e3](https://github.com/descope/descope-swift/commit/e1a45e37604ff27c92728ec999e3e33afb24fa30))

## [0.12.0](https://github.com/descope/descope-swift/compare/0.11.2...0.12.0) (2026-10-19)


### ⚠ BREAKING CHANGES

* fold session lifecycle into the session manager ([#158](https://github.com/descope/descope-swift/issues/158))

### Features

* **flows:** include traceId in flow errors ([#159](https://github.com/descope/descope-swift/issues/159)) ([59d32e8](https://github.com/descope/descope-swift/commit/59d32e864b35f3eac5b819c39fe88d97a55f8a0a))


### Code Refactoring

* fold session lifecycle into the session manager ([#158](https://github.com/descope/descope-swift/issues/158)) ([bc5ed35](https://github.com/descope/descope-swift/commit/bc5ed35cc05e8f9753046a2a8928016fdc82efae))
