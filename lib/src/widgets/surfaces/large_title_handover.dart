/// The `GlassLargeTitleController.collapseProgress` past which the navigation
/// title belongs to the bar rather than to the large title.
///
/// `GlassAppBar` keeps its title fully transparent up to this progress and
/// fades it in after it; `GlassLargeTitle` takes its title out of the
/// semantics tree past it. So a screen reader finds exactly one navigation
/// title at every scroll offset: the large one while it is the one on screen,
/// and the bar's once it takes over, never both and never an invisible one.
const double largeTitleHandoverProgress = 0.5;
