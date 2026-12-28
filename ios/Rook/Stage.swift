import SwiftUI

// Where the board and its controls go for any window: every iPhone, iPad and split, and iPhone Duo
// closed, open or partly folded. It only looks at the space there is, never at the device.
struct Stage: Equatable {
    var header = CGRect.zero, board = CGRect.zero, footer = CGRect.zero

    private static let margin: CGFloat = 18
    private static let gap: CGFloat = 28
    private static let panel: ClosedRange<CGFloat> = 270...400

    // A fold is the strip that a partly closed iPhone Duo takes out of the middle.
    init(_ size: CGSize, fold: CGRect? = nil, analysis: Bool = false) {
        guard size.width > 0, size.height > 0 else { return }
        if let fold {
            if fold.height > fold.width {
                // Held like a book, with the board on one page and the controls on the other.
                beside(CGRect(x: 0, y: 0, width: fold.minX, height: size.height),
                       CGRect(x: fold.maxX, y: 0, width: size.width - fold.maxX, height: size.height))
            } else {
                // Set down like a laptop, with the board standing up.
                let side = max(0, min(size.width - 2 * Self.margin, fold.minY - Self.flames(size.height) - 8))
                board = CGRect(x: (size.width - side) / 2, y: fold.minY - 8 - side, width: side, height: side)
                let width = min(size.width - 2 * Self.margin, max(side, 440))
                let top = Self.top(size.height - fold.maxY - 220, analysis)
                header = CGRect(x: (size.width - width) / 2, y: fold.maxY + 8, width: width, height: top)
                footer = CGRect(x: header.minX, y: header.maxY, width: width, height: max(0, size.height - header.maxY))
            }
            return
        }
        // Whichever arrangement gives the larger board.
        let stacked = min(size.width - 2 * Self.margin, size.height - (analysis ? 316 : 264))
        let room = size.width - 2 * Self.margin - Self.gap
        let across = min(room - Self.panel.lowerBound, size.height - Self.flames(size.height) - 12)
        if across > stacked {
            let width = min(Self.panel.upperBound, room - across)
            let left = (size.width - across - Self.gap - width) / 2
            beside(CGRect(x: left - Self.margin, y: 0, width: across + 2 * Self.margin, height: size.height),
                   CGRect(x: left + across + Self.gap - Self.margin, y: 0, width: width + 2 * Self.margin, height: size.height))
        } else {
            let side = max(0, stacked)
            let spare = size.height - side
            let top = analysis ? min(116, spare * 0.3) : min(106, spare * 0.27)
            // A tall, narrow window keeps the controls near the board.
            let bottom = min(spare - top, 340)
            let width = min(size.width - 2 * Self.margin, max(side, 440))
            header = CGRect(x: (size.width - width) / 2, y: (spare - top - bottom) / 2, width: width, height: top)
            board = CGRect(x: (size.width - side) / 2, y: header.maxY, width: side, height: side)
            footer = CGRect(x: header.minX, y: board.maxY, width: width, height: bottom)
        }
    }

    private mutating func beside(_ page: CGRect, _ other: CGRect) {
        let flames = Self.flames(page.height)
        let side = max(0, min(page.width - 2 * Self.margin, page.height - flames - 12))
        board = CGRect(x: page.midX - side / 2, y: flames + (page.height - flames - 12 - side) / 2, width: side, height: side)
        let width = max(0, min(Self.panel.upperBound, other.width - 2 * Self.margin))
        let height = min(max(side, page.height * 0.9), 460)
        let top = Self.top(height * 0.27, false)
        header = CGRect(x: other.midX - width / 2, y: max(0, min(board.midY - height / 2, page.height - height)),
                        width: width, height: top)
        footer = CGRect(x: header.minX, y: header.maxY, width: width, height: height - top)
    }

    // The streak fire burns above the board.
    private static func flames(_ height: CGFloat) -> CGFloat { min(40, height * 0.05) }
    private static func top(_ room: CGFloat, _ analysis: Bool) -> CGFloat { min(analysis ? 116 : 106, max(76, room)) }
}

// Moves the same three views around, so the board keeps its state when the window changes.
struct StageLayout: Layout {
    let stage: Stage

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, [stage.header, stage.board, stage.footer]) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                       proposal: ProposedViewSize(frame.size))
        }
    }
}

extension GeometryProxy {
    var fold: CGRect? {
        guard #available(iOS 27.1, *) else { return nil }
        return reservedRegions(kind: .division).first?.frame
    }
}
