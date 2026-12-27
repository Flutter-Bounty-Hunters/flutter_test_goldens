## 0.2.0
### Dec 26, 2026
* ADJUSTMENT: Removed PNG metadata from this package, now using open_golden as the PNG protocol 

## 0.1.0
### Aug 30, 2026
* FEATURE: Add CLI command to `extract` individual golden images from a scene.
* FEATURE: Add pixel tolerances to `Timeline` photos.

## 0.0.13
### July 27, 2026
* FIX: Regression - previous font loading reversion didn't load fonts at correct place in test definitions.

## 0.0.12
### June 25, 2026
* REVERT: Bring back font loading in each test runner.

## 0.0.11
### April 26, 2026
* FEATURE: Users can provide a custom `FlutterCamera` to generate the screenshots
  for a `Gallery`.

## 0.0.10
### April 1, 2026
* FEATURE: Add `FakeScreen` widget which adds a `MediaQuery` and also adds a software
  keyboard simulator, which renders a fake keyboard, and takes up space similar to a
  real software keyboard.

## 0.0.9
### Match 26, 2026
 * [BREAKING] - ADJUSTMENT: Always run gallery setup function, even when an item has its own setup function

## 0.0.8
### March 21, 2026
 * FIX: Don't let widget state leak from one screenshot to the next.

## 0.0.7
### July 9, 2025
 * ADJUSTMENT: Change pixel snapping widgets to prefer bigger sizes instead of smaller.

## 0.0.6
### July 8, 2025
 * FEATURE: Added widgets for to snap children to whole-pixel offsets, and snap size to whole pixels.
   * `PixelSnapCenter`
   * `PixelSnapAlign`
   * `PixelSnapRow`
   * `PixelSnapColumn`
   * `PixelSnapFlex`

## 0.0.5
### July 6, 2025
 * FEATURE: Add itemSetup to Gallery so that a single setup can be applied to all items.
 * FEATURE: Timeline now accepts a desired windowSize which it applies to the physicalSize in the test.
 * FIX: Make use of given spacing in GridGoldenSceneLayout
 * FIX/ADJUSTMENT: Don't paint to Canvas before taking photo with FlutterCamera - this broke nuanced render object and layer behavior in follow_the_leader. Instead, use toImageSync() on the existing RepaintBoundary.
 * ADJUSTMENT: Changed GridSceneLayout to use default item decorator and background to match existing behavior of FlexSceneLayout.
 * ADJUSTMENT: When a Gallery is given item constraints, it now sets its physicalSize to match the max bounds.
 * ADJUSTMENT: Changed the existing "minimal" Timeline itemScaffold to become the "standard" one, and then created a true "minimal" itemScaffold that makes no decisions about theme, background color, or padding.
 * ADJUSTMENT: Renamed "pump" method in Timeline to say "builder" because that's more of what it is.

## 0.0.4
### July 4, 2025
 * FIX: Blank failure images were being generated for passing tests.
 * FEATURE: Pixel mismatch tolerances for `SingleShot` and `Gallery`.

## 0.0.3
### July 4, 2025
Messed up this release. Replaced by `v0.0.4`.

## 0.0.2
### June 24, 2025 - Alpha
 * FEATURE: `SingleShot`: A Golden Scene that shows a single screenshot with an ergonomic API.
 * FEATURE: `Gallery`: A Golden Scene that screenshots independent widget trees.
 * FEATURE: `Timeline`: A Golden Scene that screenshots the same widget tree over time.
 * FEATURE: Detailed failure reports that go well beyond Flutter and `golden_toolkit` reporting.
 * FEATURE: Failure Scenes MVP: A scene that shows failing goldens with mismatch visualizations.
 * FEATURE: Golden Scene metadata is tracked in PNG metadata.
 * FEATURE: A variety of marketing goldens are available in the package docs.

## 0.0.1
### Feb 24, 2025 - Initial release
 * FEATURE: `GoldenCamera`: Takes and stores photos.
