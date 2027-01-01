import Testing

/// Tags separating pure-CPU tests (model, file format, UI state, inspector rules, control
/// socket/parser) from tests that compile or run Metal shaders, `Renderer`, `Denoiser`, or movie
/// encoding pipelines, so pure-CPU tests can be filtered on their own in Xcode or Swift Testing.
nonisolated extension Tag {
    @Tag static var model: Self
    @Tag static var gpu: Self
}
