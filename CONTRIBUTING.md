# Contributing to GraphModel

Thanks for your interest in GraphModel! 👋

## Found a Bug? 🐛

Please [open an issue](https://github.com/stalkermv/GraphModel/issues/new/choose) with:
- What you expected to happen
- What actually happened
- Steps to reproduce (code snippets welcome!)
- Environment details (platform, Swift version)

## Ready to Contribute? 🚀

You need Xcode 26 or later (Swift 6.2 or later).

1. **Fork and clone**
   ```bash
   git clone https://github.com/YOUR_USERNAME/GraphModel.git
   cd GraphModel
   ```

2. **Create a branch**
   ```bash
   git checkout -b feature/your-awesome-idea
   ```

3. **Make your changes**
   - Keep code style consistent with the existing codebase
   - Add DocC comments for new public APIs, and update the articles in
     `Sources/GraphModel/Documentation.docc` when behavior changes
   - Add tests for new behavior; when a change can affect speed, run the
     benchmarks before and after

4. **Verify locally**
   ```bash
   swift build -Xswiftc -strict-concurrency=complete
   swift test --parallel -Xswiftc -strict-concurrency=complete
   swiftformat --lint .
   ```

   Build the DocC documentation (it must build without warnings):
   ```bash
   DOCS_DIR="$(mktemp -d)"
   swift package --allow-writing-to-directory "$DOCS_DIR" \
     generate-documentation --target GraphModel --target GraphModelSwiftUI \
     --enable-experimental-combined-documentation \
     --output-path "$DOCS_DIR"
   ```

   Run the benchmarks:
   ```bash
   cd Benchmarks && swift run -c release
   ```

5. **Open a pull request**
   - Push your branch and submit a PR against `main`
   - Describe the change and link related issues
   - The CI workflow must pass before the PR can be merged

## Code Style Guidelines

- Use Apple's standard naming conventions
- Avoid force unwraps unless you are absolutely sure
- Keep files short and give each extension file one owner type
- Document macros and user-facing types with `///` comments

## Commit Messages

- Keep them concise yet descriptive (e.g. `Keep order when moving targets`)
- Reference GitHub issues when applicable (e.g. `Fix #42`)

## Releases

See [RELEASING.md](RELEASING.md).

## License

By contributing, you agree that your contributions will be licensed under the [MIT License](LICENSE).
