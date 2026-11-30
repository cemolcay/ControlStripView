import UIKit

/// Lays out one line of items, horizontally or vertically.
///
/// When the items are shorter than the strip, `fill` decides how they use the free length. When
/// they are longer, they keep their minimum size and spacing, and the strip scrolls.
///
/// An item is any view: one control, or a view that holds a heading and some controls. The strip
/// measures an item from its Auto Layout fitting size. A view without constraints and without an
/// intrinsic size keeps the size that it had when it was added.
///
/// The strip puts each item in a container, and owns the frame of the container. Set an item's size
/// with constraints on the item, not with its frame.
open class ControlStripView: UIScrollView {
    /// How the items use the free length.
    public enum Fill: Equatable {
        /// Items keep their size and spacing, packed at the start.
        case none
        /// Items keep their size and spacing, centered as one block. When they do not fit, the
        /// strip scrolls from the first item.
        case center
        /// Items keep their size. The gaps between them grow.
        case spacing
        /// All items have the same length and grow. The gaps keep the minimum spacing. Items that
        /// reach `maximum` are packed at the start.
        case equalItems(minimum: CGFloat, maximum: CGFloat? = nil)
    }

    /// The position of an item on the cross axis.
    public enum Alignment {
        case fill, leading, center, trailing
    }

    public var axis: NSLayoutConstraint.Axis = .horizontal {
        didSet { if axis != oldValue { updatePriorities(); setNeedsItemLayout() } }
    }

    public var fill: Fill = .spacing {
        didSet { if fill != oldValue { setNeedsItemLayout() } }
    }

    /// The gap between items when the strip scrolls. `Fill.spacing` can make the gap larger.
    public var minimumSpacing: CGFloat = 8 {
        didSet { if minimumSpacing != oldValue { setNeedsItemLayout() } }
    }

    /// The cross-axis alignment of the items that do not have their own.
    public var alignment: Alignment = .fill {
        didSet { if alignment != oldValue { setNeedsItemLayout() } }
    }

    /// The items in layout order. Hidden items are present.
    public var items: [UIView] { slots.map(\.item) }

    private var slots: [Slot] = []
    private var needsItemLayout = true
    private var laidOutSize = CGSize.zero
    private var laidOutInset = UIEdgeInsets.zero

    public init(axis: NSLayoutConstraint.Axis = .horizontal, fill: Fill = .spacing,
                minimumSpacing: CGFloat = 8, alignment: Alignment = .fill) {
        super.init(frame: .zero)
        self.axis = axis
        self.fill = fill
        self.minimumSpacing = minimumSpacing
        self.alignment = alignment
        commonInit()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        updatePriorities()
    }

    // MARK: Items

    /// Replaces all items. An item that stays keeps its place in the view hierarchy, so a touch on
    /// it continues. All items get the alignment of the strip.
    public func setItems(_ views: [UIView]) {
        let old = slots
        slots = views.map { view in
            let slot = old.first { $0.item === view } ?? Slot(item: view)
            slot.alignment = nil
            return slot
        }
        old.filter { slot in !slots.contains { $0 === slot } }.forEach { $0.detach() }
        slots.filter { $0.superview !== self }.forEach(addSubview)
        setNeedsItemLayout()
    }

    /// Adds an item at the end. `alignment` replaces the alignment of the strip for this item.
    public func addItem(_ view: UIView, alignment: Alignment? = nil) {
        insertItem(view, at: slots.count, alignment: alignment)
    }

    public func insertItem(_ view: UIView, at index: Int, alignment: Alignment? = nil) {
        removeItem(view)
        let slot = Slot(item: view)
        slot.alignment = alignment
        slots.insert(slot, at: min(max(0, index), slots.count))
        addSubview(slot)
        setNeedsItemLayout()
    }

    public func removeItem(_ view: UIView) {
        guard let index = slots.firstIndex(where: { $0.item === view }) else { return }
        slots.remove(at: index).detach()
        setNeedsItemLayout()
    }

    public func removeAllItems() {
        setItems([])
    }

    /// Measures the items again. Call it after an item changes its size or its `isHidden`.
    public func setNeedsItemLayout() {
        slots.forEach { $0.measuredSizes.removeAll() }
        needsItemLayout = true
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    // MARK: Sizing

    /// The cross axis fits the largest item. The main axis has no intrinsic size.
    open override var intrinsicContentSize: CGSize {
        let cross = minimumSize(cross: nil)[cross: axis]
        return axis == .horizontal
            ? CGSize(width: UIView.noIntrinsicMetric, height: cross)
            : CGSize(width: cross, height: UIView.noIntrinsicMetric)
    }

    /// The size of the items at the minimum spacing, not larger than `size` on the main axis.
    open override func sizeThatFits(_ size: CGSize) -> CGSize {
        let proposed = size[cross: axis]
        let cross = proposed > 0 && proposed < Slot.unbounded
            ? max(0, proposed - adjustedContentInset.length(axis.other)) : nil
        var result = minimumSize(cross: cross)
        result[main: axis] = min(result[main: axis], size[main: axis])
        return result
    }

    private var visibleSlots: [Slot] { slots.filter { !$0.item.isHidden } }

    /// The smallest size of the strip that shows all items, with the content insets. `cross` is the
    /// cross length that the items get, or nil when it is not known.
    private func minimumSize(cross: CGFloat?) -> CGSize {
        let visible = visibleSlots
        var size = CGSize.zero
        size[main: axis] = minimumLength(of: visible, cross: cross) + adjustedContentInset.length(axis)
        size[cross: axis] = (visible.map { measure($0, cross: nil)[cross: axis] }.max() ?? 0)
            + adjustedContentInset.length(axis.other)
        return size
    }

    private func minimumLength(of visible: [Slot], cross: CGFloat?) -> CGFloat {
        guard !visible.isEmpty else { return 0 }
        let gaps = CGFloat(visible.count - 1) * max(0, minimumSpacing)
        if case .equalItems(let minimum, _) = fill {
            return CGFloat(visible.count) * max(0, minimum) + gaps
        }
        return visible.reduce(gaps) { $0 + measure($1, cross: cross)[main: axis] }
    }

    /// An item that fills the cross axis is measured at that cross length, because its length can
    /// depend on it (a multi-line label, a grid). Other items are measured at their own size.
    private func measure(_ slot: Slot, cross: CGFloat?) -> CGSize {
        let cross = (slot.alignment ?? alignment) == .fill ? cross : nil
        if let size = slot.measuredSizes[cross] { return size }
        let scale = pixelScale
        let size = slot.fittingSize(cross: cross, axis: axis)
        let rounded = CGSize(width: (size.width * scale).rounded(.up) / scale,
                             height: (size.height * scale).rounded(.up) / scale)
        slot.measuredSizes[cross] = rounded
        return rounded
    }

    private var pixelScale: CGFloat {
        traitCollection.displayScale > 0 ? traitCollection.displayScale : UIScreen.main.scale
    }

    private func updatePriorities() {
        setContentHuggingPriority(.required, for: axis.other)
        setContentCompressionResistancePriority(.required, for: axis.other)
        setContentHuggingPriority(.defaultLow, for: axis)
        setContentCompressionResistancePriority(.defaultHigh, for: axis)
    }

    open override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        if previous?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory
            || previous?.displayScale != traitCollection.displayScale {
            setNeedsItemLayout()
        }
    }

    // MARK: Layout

    /// A scroll view also gets a layout pass on each scroll step, so this does the work only after
    /// a change.
    open override func layoutSubviews() {
        super.layoutSubviews()
        let size = bounds.size
        let resized = size != laidOutSize || adjustedContentInset != laidOutInset
        guard size.width > 0, size.height > 0, needsItemLayout || resized else { return }
        needsItemLayout = false
        laidOutSize = size
        laidOutInset = adjustedContentInset
        if resized { slots.forEach { $0.forgetConstrainedSizes() } }
        layoutItems()
        if resized || !(isTracking || isDecelerating) { clampOffset() }
    }

    private func layoutItems() {
        let available = max(0, bounds.size[main: axis] - adjustedContentInset.length(axis))
        let crossAvailable = max(0, bounds.size[cross: axis] - adjustedContentInset.length(axis.other))
        let visible = visibleSlots
        let gapCount = CGFloat(max(0, visible.count - 1))
        let minimum = minimumLength(of: visible, cross: crossAvailable)

        var gap = max(0, minimumSpacing)
        var equalLength: CGFloat?
        var position: CGFloat = 0
        switch fill {
        case .none:
            break
        case .center:
            position = max(0, available - minimum) / 2
        case .spacing:
            if gapCount > 0 { gap += max(0, available - minimum) / gapCount }
        case .equalItems(let smallest, let largest):
            if !visible.isEmpty {
                let share = (available - gapCount * gap) / CGFloat(visible.count)
                equalLength = max(max(0, smallest), min(share, largest ?? share))
            }
        }

        let scale = pixelScale
        func pixel(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
        for slot in slots {
            slot.isHidden = slot.item.isHidden
            guard !slot.isHidden else { continue }
            let measured = measure(slot, cross: crossAvailable)
            let length = equalLength ?? measured[main: axis]
            let alignment = slot.alignment ?? self.alignment
            let cross = alignment == .fill ? crossAvailable : measured[cross: axis]
            let crossPosition: CGFloat
            switch alignment {
            case .fill, .leading: crossPosition = 0
            case .center: crossPosition = (crossAvailable - cross) / 2
            case .trailing: crossPosition = crossAvailable - cross
            }
            // Round the edges, not the length, so the items end exactly at the end of the strip.
            let start = pixel(position)
            let end = pixel(position + length)
            var frame = CGRect.zero
            frame.origin[main: axis] = start
            frame.origin[cross: axis] = pixel(crossPosition)
            frame.size[main: axis] = end - start
            frame.size[cross: axis] = cross
            slot.frame = frame
            position += length + gap
        }

        var content = CGSize.zero
        content[main: axis] = max(available, minimum)
        content[cross: axis] = crossAvailable
        if contentSize != content { contentSize = content }
    }

    private func clampOffset() {
        let inset = adjustedContentInset
        var offset = contentOffset
        offset.x = max(-inset.left, min(offset.x, contentSize.width + inset.right - bounds.width))
        offset.y = max(-inset.top, min(offset.y, contentSize.height + inset.bottom - bounds.height))
        if offset != contentOffset { contentOffset = offset }
    }
}

/// Holds one item. The strip sets the frame of the slot. Constraints keep the item on the slot. The
/// far edges are below required, so a size that the item insists on is not a conflict.
private final class Slot: UIView {
    let item: UIView
    var alignment: ControlStripView.Alignment?
    /// The measured sizes. The key is the cross length of the measurement, nil for no limit.
    var measuredSizes: [CGFloat?: CGSize] = [:]
    private let initialSize: CGSize

    init(item: UIView) {
        self.item = item
        initialSize = item.bounds.size
        super.init(frame: .zero)
        item.translatesAutoresizingMaskIntoConstraints = false
        addSubview(item)
        let trailing = item.trailingAnchor.constraint(equalTo: trailingAnchor)
        let bottom = item.bottomAnchor.constraint(equalTo: bottomAnchor)
        trailing.priority = UILayoutPriority(999)
        bottom.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            item.leadingAnchor.constraint(equalTo: leadingAnchor),
            item.topAnchor.constraint(equalTo: topAnchor),
            trailing, bottom
        ])
    }

    required init?(coder: NSCoder) { fatalError("Create Slot with an item") }

    /// The item can already have a new superview.
    func detach() {
        if item.superview === self { item.removeFromSuperview() }
        removeFromSuperview()
    }

    /// A length at or above this is not a real size.
    static let unbounded: CGFloat = 100_000

    func forgetConstrainedSizes() {
        measuredSizes = measuredSizes.filter { $0.key == nil }
    }

    /// The initial size comes before `sizeThatFits`, because the default `sizeThatFits` returns the
    /// current bounds, and the strip changes these. The cross length is a little below required, so
    /// an item that insists on its own size is not a conflict.
    func fittingSize(cross: CGFloat?, axis: NSLayoutConstraint.Axis) -> CGSize {
        var target = UIView.layoutFittingCompressedSize
        var proposal = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        if let cross {
            target[cross: axis] = cross
            proposal[cross: axis] = cross
        }
        let crossPriority: UILayoutPriority = cross == nil ? .fittingSizeLevel : UILayoutPriority(999)
        let fitting = item.systemLayoutSizeFitting(
            target,
            withHorizontalFittingPriority: axis == .horizontal ? .fittingSizeLevel : crossPriority,
            verticalFittingPriority: axis == .horizontal ? crossPriority : .fittingSizeLevel)
        let natural = item.sizeThatFits(proposal)
        func first(_ lengths: CGFloat...) -> CGFloat { lengths.first { $0 > 0 && $0 < Self.unbounded } ?? 0 }
        return CGSize(width: first(fitting.width, initialSize.width, natural.width),
                      height: first(fitting.height, initialSize.height, natural.height))
    }
}

// MARK: - Axis helpers

private extension NSLayoutConstraint.Axis {
    var other: NSLayoutConstraint.Axis { self == .horizontal ? .vertical : .horizontal }
}

private extension CGSize {
    subscript(main axis: NSLayoutConstraint.Axis) -> CGFloat {
        get { axis == .horizontal ? width : height }
        set { if axis == .horizontal { width = newValue } else { height = newValue } }
    }

    subscript(cross axis: NSLayoutConstraint.Axis) -> CGFloat {
        get { self[main: axis.other] }
        set { self[main: axis.other] = newValue }
    }
}

private extension CGPoint {
    subscript(main axis: NSLayoutConstraint.Axis) -> CGFloat {
        get { axis == .horizontal ? x : y }
        set { if axis == .horizontal { x = newValue } else { y = newValue } }
    }

    subscript(cross axis: NSLayoutConstraint.Axis) -> CGFloat {
        get { self[main: axis.other] }
        set { self[main: axis.other] = newValue }
    }
}

private extension UIEdgeInsets {
    func length(_ axis: NSLayoutConstraint.Axis) -> CGFloat {
        axis == .horizontal ? left + right : top + bottom
    }
}
