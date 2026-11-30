import UIKit
import XCTest
@testable import ControlStripView

/// Each case runs on both axes. Lengths are on the main axis. `thickness` is on the cross axis.
@MainActor
final class ControlStripViewTests: XCTestCase {
    private let axes: [NSLayoutConstraint.Axis] = [.horizontal, .vertical]
    private let thickness: CGFloat = 40

    private func size(_ length: CGFloat, _ cross: CGFloat, _ axis: NSLayoutConstraint.Axis) -> CGSize {
        axis == .horizontal ? CGSize(width: length, height: cross) : CGSize(width: cross, height: length)
    }

    private func item(_ length: CGFloat, _ axis: NSLayoutConstraint.Axis, cross: CGFloat? = nil) -> UIView {
        let view = UIView()
        let size = size(length, cross ?? thickness, axis)
        view.widthAnchor.constraint(equalToConstant: size.width).isActive = true
        view.heightAnchor.constraint(equalToConstant: size.height).isActive = true
        return view
    }

    private func strip(_ axis: NSLayoutConstraint.Axis, _ fill: ControlStripView.Fill = .spacing,
                       lengths: [CGFloat] = [100, 50, 100], spacing: CGFloat = 10) -> ControlStripView {
        let strip = ControlStripView(axis: axis, fill: fill, minimumSpacing: spacing)
        strip.setItems(lengths.map { item($0, axis) })
        return strip
    }

    private func lay(_ strip: ControlStripView, _ length: CGFloat, cross: CGFloat? = nil) {
        strip.frame = CGRect(origin: .zero, size: size(length, cross ?? thickness, strip.axis))
        strip.setNeedsLayout()
        strip.layoutIfNeeded()
    }

    private func frames(_ strip: ControlStripView) -> [CGRect] {
        strip.items.map { $0.convert($0.bounds, to: strip) }
    }

    /// The start and end of each item on the main axis.
    private func spans(_ strip: ControlStripView) -> [[CGFloat]] {
        frames(strip).map { strip.axis == .horizontal ? [$0.minX, $0.maxX] : [$0.minY, $0.maxY] }
    }

    private func crossSpans(_ strip: ControlStripView) -> [[CGFloat]] {
        frames(strip).map { strip.axis == .horizontal ? [$0.minY, $0.maxY] : [$0.minX, $0.maxX] }
    }

    private func contentLength(_ strip: ControlStripView) -> CGFloat {
        strip.axis == .horizontal ? strip.contentSize.width : strip.contentSize.height
    }

    func testSpacingGrowsWhenTheItemsFit() {
        for axis in axes {
            let strip = strip(axis)
            lay(strip, 350)
            XCTAssertEqual(spans(strip), [[0, 100], [150, 200], [250, 350]])
            XCTAssertEqual(contentLength(strip), 350)
        }
    }

    func testExactFitAndOverflowKeepTheMinimumSpacing() {
        for axis in axes {
            let strip = strip(axis)
            for length: CGFloat in [270, 269, 100, 1] {
                lay(strip, length)
                XCTAssertEqual(spans(strip), [[0, 100], [110, 160], [170, 270]])
                XCTAssertEqual(contentLength(strip), 270)
            }
        }
    }

    func testNoneIsPackedAtTheStart() {
        for axis in axes {
            let strip = strip(axis, .none)
            lay(strip, 500)
            XCTAssertEqual(spans(strip), [[0, 100], [110, 160], [170, 270]])
            XCTAssertEqual(contentLength(strip), 500)
            lay(strip, 200)
            XCTAssertEqual(contentLength(strip), 270)
        }
    }

    func testCenterIsOneBlockAndScrollsFromTheFirstItem() {
        for axis in axes {
            let strip = strip(axis, .center)
            lay(strip, 370)
            XCTAssertEqual(spans(strip), [[50, 150], [160, 210], [220, 320]])
            XCTAssertEqual(contentLength(strip), 370)
            lay(strip, 200)
            XCTAssertEqual(spans(strip), [[0, 100], [110, 160], [170, 270]])
            XCTAssertEqual(contentLength(strip), 270)
            XCTAssertEqual(strip.contentOffset, .zero)
            strip.alignment = .center
            lay(strip, 370, cross: 100)
            XCTAssertEqual(crossSpans(strip)[0], [30, 70])
            XCTAssertEqual(spans(strip)[0], [50, 150])
        }
    }

    func testStripsNestOnTheOtherAxis() {
        let controls = ControlStripView(minimumSpacing: 10)
        controls.setItems((0..<3).map { _ in item(100, .horizontal, cross: 88) })
        let steps = ControlStripView(fill: .equalItems(minimum: 30), minimumSpacing: 5)
        steps.setItems((0..<4).map { _ in item(30, .horizontal, cross: 32) })
        let screen = ControlStripView(axis: .vertical, fill: .center, minimumSpacing: 8)
        screen.setItems([controls, steps])
        lay(screen, 228, cross: 400)
        XCTAssertEqual(frames(screen), [CGRect(x: 0, y: 50, width: 400, height: 88), CGRect(x: 0, y: 146, width: 400, height: 32)])
        XCTAssertEqual(contentLength(controls), 400)
        lay(screen, 100, cross: 200)
        XCTAssertEqual(frames(screen), [CGRect(x: 0, y: 0, width: 200, height: 88), CGRect(x: 0, y: 96, width: 200, height: 32)])
        XCTAssertEqual(contentLength(controls), 320)
        XCTAssertEqual(contentLength(screen), 128)
    }

    func testAFillingItemIsMeasuredAtTheCrossLength() {
        let label = UILabel()
        label.numberOfLines = 0
        label.text = Array(repeating: "word", count: 40).joined(separator: " ")
        let strip = ControlStripView(axis: .vertical, fill: .none)
        strip.setItems([label])
        lay(strip, 50, cross: 1000)
        let wide = contentLength(strip)
        lay(strip, 50, cross: 100)
        XCTAssertGreaterThan(contentLength(strip), wide * 2)
        XCTAssertEqual(crossSpans(strip), [[0, 100]])
    }

    func testEqualItemsGrowBetweenMinimumAndMaximum() {
        for axis in axes {
            let strip = ControlStripView(axis: axis, fill: .equalItems(minimum: 30, maximum: 60), minimumSpacing: 10)
            strip.setItems((0..<4).map { _ in UIView() })
            lay(strip, 230)
            XCTAssertEqual(spans(strip), [[0, 50], [60, 110], [120, 170], [180, 230]])
            XCTAssertEqual(contentLength(strip), 230)
            lay(strip, 1000)
            XCTAssertEqual(spans(strip).last, [210, 270])
            XCTAssertEqual(contentLength(strip), 1000)
            lay(strip, 100)
            XCTAssertEqual(spans(strip).last, [120, 150])
            XCTAssertEqual(contentLength(strip), 150)
            strip.fill = .equalItems(minimum: 30)
            lay(strip, 1030)
            XCTAssertEqual(spans(strip).last, [780, 1030])
        }
    }

    func testPixelRoundingEndsAtTheEndOfTheStrip() {
        for axis in axes {
            for count in 1...32 {
                let equal = ControlStripView(axis: axis, fill: .equalItems(minimum: 1), minimumSpacing: 4)
                equal.setItems((0..<count).map { _ in UIView() })
                lay(equal, 803)
                XCTAssertEqual(spans(equal).last?[1], 803)
                XCTAssertEqual(contentLength(equal), 803)
            }
            let spread = strip(axis, lengths: Array(repeating: 33, count: 8))
            lay(spread, 803)
            XCTAssertEqual(spans(spread).last?[1], 803)
            XCTAssertEqual(contentLength(spread), 803)
        }
    }

    func testNoItemsAndOneItem() {
        for axis in axes {
            let strip = strip(axis, lengths: [])
            lay(strip, 200)
            XCTAssertEqual(contentLength(strip), 200)
            strip.addItem(item(50, axis))
            lay(strip, 200)
            XCTAssertEqual(spans(strip), [[0, 50]])
            XCTAssertEqual(contentLength(strip), 200)
            lay(strip, 20)
            XCTAssertEqual(contentLength(strip), 50)
        }
    }

    func testHiddenItemsTakeNoSpace() {
        for axis in axes {
            let strip = strip(axis)
            lay(strip, 350)
            let middle = strip.items[1]
            middle.isHidden = true
            strip.setNeedsItemLayout()
            strip.layoutIfNeeded()
            XCTAssertEqual(spans(strip)[0], [0, 100])
            XCTAssertEqual(spans(strip)[2], [250, 350])
            lay(strip, 100)
            XCTAssertEqual(contentLength(strip), 210)
            middle.isHidden = false
            strip.setNeedsItemLayout()
            strip.layoutIfNeeded()
            XCTAssertEqual(contentLength(strip), 270)
        }
    }

    func testAlignment() {
        for axis in axes {
            let strip = ControlStripView(axis: axis, minimumSpacing: 0, alignment: .leading)
            strip.addItem(item(10, axis, cross: 20))
            strip.addItem(item(10, axis, cross: 20), alignment: .center)
            strip.addItem(item(10, axis, cross: 20), alignment: .trailing)
            let filling = UIView()
            strip.addItem(filling, alignment: .fill)
            lay(strip, 100, cross: 60)
            XCTAssertEqual(crossSpans(strip), [[0, 20], [20, 40], [40, 60], [0, 60]])
        }
    }

    func testItemKinds() {
        for axis in axes {
            let label = UILabel()
            label.text = "Label"
            let labelSize = label.intrinsicContentSize
            let largestLabel = axis == .horizontal ? labelSize.height : labelSize.width
            let framed = UIView(frame: CGRect(origin: .zero, size: size(70, 30, axis)))
            let stack = UIStackView(arrangedSubviews: [item(20, axis), item(20, axis)])
            stack.axis = axis
            stack.spacing = 5
            let nested = ControlStripView(axis: axis, minimumSpacing: 5)
            nested.setItems([item(10, axis), item(10, axis)])
            let strip = ControlStripView(axis: axis, fill: .none, minimumSpacing: 0)
            strip.setItems([framed, stack, nested, label])
            lay(strip, 500)
            XCTAssertEqual(spans(strip)[0], [0, 70])
            XCTAssertEqual(spans(strip)[1], [70, 115])
            XCTAssertEqual(spans(strip)[2], [115, 140])
            XCTAssertGreaterThan(spans(strip)[3][1], 140)
            // A stretched frame-based item does not change its measured size.
            strip.setNeedsItemLayout()
            lay(strip, 500, cross: 200)
            strip.setNeedsItemLayout()
            let fitting = strip.sizeThatFits(size(1000, 1000, axis))
            XCTAssertEqual(axis == .horizontal ? fitting.height : fitting.width, max(thickness, largestLabel))
        }
    }

    func testAnItemCanChangeItsSize() {
        for axis in axes {
            let strip = strip(axis, lengths: [100, 50])
            lay(strip, 100)
            let first = strip.items[0]
            let constraint = first.constraints.first { $0.constant == 100 }
            constraint?.constant = 140
            strip.setNeedsItemLayout()
            strip.layoutIfNeeded()
            XCTAssertEqual(contentLength(strip), 200)
        }
    }

    func testAnOverflowingOffsetIsClampedWhenTheStripGrows() {
        for axis in axes {
            let strip = strip(axis)
            lay(strip, 100)
            strip.contentOffset = axis == .horizontal ? CGPoint(x: 170, y: 0) : CGPoint(x: 0, y: 170)
            lay(strip, 200)
            XCTAssertEqual(axis == .horizontal ? strip.contentOffset.x : strip.contentOffset.y, 70)
            lay(strip, 400)
            XCTAssertEqual(strip.contentOffset, .zero)
        }
    }

    func testAScrollStepKeepsTheOffset() {
        for axis in axes {
            let strip = strip(axis)
            lay(strip, 100)
            strip.contentOffset = axis == .horizontal ? CGPoint(x: 60, y: 0) : CGPoint(x: 0, y: 60)
            strip.layoutIfNeeded()
            strip.setNeedsItemLayout()
            strip.layoutIfNeeded()
            XCTAssertEqual(axis == .horizontal ? strip.contentOffset.x : strip.contentOffset.y, 60)
        }
    }

    func testContentInset() {
        for axis in axes {
            let strip = strip(axis)
            strip.contentInset = axis == .horizontal ? UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 20)
                : UIEdgeInsets(top: 10, left: 0, bottom: 20, right: 0)
            lay(strip, 380)
            XCTAssertEqual(contentLength(strip), 350)
            XCTAssertEqual(spans(strip), [[0, 100], [150, 200], [250, 350]])
        }
    }

    func testSizing() {
        for axis in axes {
            let strip = strip(axis)
            let none = UIView.noIntrinsicMetric
            XCTAssertEqual(strip.intrinsicContentSize, size(none, thickness, axis))
            XCTAssertEqual(strip.sizeThatFits(size(1000, 1000, axis)), size(270, thickness, axis))
            XCTAssertEqual(strip.sizeThatFits(size(200, 1000, axis)), size(200, thickness, axis))
            let wide = strip.systemLayoutSizeFitting(
                size(500, 0, axis),
                withHorizontalFittingPriority: axis == .horizontal ? .required : .fittingSizeLevel,
                verticalFittingPriority: axis == .horizontal ? .fittingSizeLevel : .required)
            XCTAssertEqual(wide, size(500, thickness, axis))
        }
    }

    func testTheAxisCanChange() {
        let strip = ControlStripView(fill: .spacing, minimumSpacing: 10)
        strip.setItems((0..<3).map { _ in item(40, .horizontal) })
        lay(strip, 200)
        XCTAssertEqual(spans(strip), [[0, 40], [80, 120], [160, 200]])
        strip.axis = .vertical
        lay(strip, 100)
        XCTAssertEqual(spans(strip), [[0, 40], [50, 90], [100, 140]])
        XCTAssertEqual(contentLength(strip), 140)
        XCTAssertEqual(strip.intrinsicContentSize, CGSize(width: 40, height: UIView.noIntrinsicMetric))
    }

    func testItemEditing() {
        let strip = strip(.horizontal, lengths: [10, 20])
        let inserted = item(30, .horizontal)
        strip.insertItem(inserted, at: 1)
        XCTAssertTrue(strip.items[1] === inserted)
        let kept = strip.items[0]
        let keptSuperview = kept.superview
        strip.setItems([inserted, kept])
        XCTAssertTrue(kept.superview === keptSuperview)
        XCTAssertEqual(strip.items.count, 2)
        strip.addItem(inserted)
        XCTAssertTrue(strip.items.last === inserted)
        XCTAssertEqual(strip.items.count, 2)
        strip.removeItem(kept)
        XCTAssertNil(kept.superview)
        // An item that moved to another view stays there.
        let other = UIView()
        other.addSubview(inserted)
        strip.removeAllItems()
        XCTAssertTrue(inserted.superview === other)
        XCTAssertTrue(strip.items.isEmpty)
    }
}
