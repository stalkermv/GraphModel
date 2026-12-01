# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed
- `.merge` no longer erases relationships the new instance leaves empty.

## [0.1.0] - 2026-11-26

### Added
- `@GraphModel`, `@Attribute(.unique)`, `@Relationship`, and `@Transient`
  macros. Attributes are stored in the model itself and observed with the
  Observation framework; any attribute type works.
- `GraphContainer` validates registered types, inverses, and count limits.
- `GraphContext` with insert policies, identity placeholders that resolve on
  insert, delete rules (`nullify`, `cascade`, `deny`, `noAction`), nested
  transactions, rollback to the last save, and validation.
- Relationships that keep their inverse in sync for one-to-one, one-to-many,
  many-to-many, and self relationships. To-many relationships are ordered.
- `$` projections for identity-based reads and throwing, ordered edits:
  `append`, `insert(_:at:)`, `move(fromOffsets:toOffset:)`, `remove`, and
  `replace`.
- `GraphFetchDescriptor` with closure or Foundation predicates, multi-key
  sorts, offsets, and limits. Sort keys are read once per model, and a limit
  uses a partial sort.
- `GraphModelSwiftUI` with `@Query`, `View.graphContainer(_:)`, and
  `View.graphContext(_:)`.

[Unreleased]: https://github.com/stalkermv/GraphModel/compare/0.1.0...HEAD
[0.1.0]: https://github.com/stalkermv/GraphModel/releases/tag/0.1.0
