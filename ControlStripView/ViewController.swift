//
//  ViewController.swift
//  ControlStripView
//
//  Created by Cem Olcay on 7/2/23.
//

import UIKit

class ViewController: UIViewController {
    @IBOutlet weak var hStrip: ControlStripView?
    @IBOutlet weak var vStrip: ControlStripView?

    override func viewDidLoad() {
        super.viewDidLoad()

        // Groups of controls: the gaps between the groups grow, or the strip scrolls.
        hStrip?.axis = .horizontal
        hStrip?.fill = .spacing
        hStrip?.minimumSpacing = 18
        hStrip?.alignment = .leading
        hStrip?.setItems([group("OSC", count: 3), group("FILTER", count: 2), group("OUT", count: 1)])

        // One centered column, or a scrolling column.
        vStrip?.axis = .vertical
        vStrip?.fill = .center
        vStrip?.alignment = .center
        vStrip?.setItems((1...6).map { control("Item \($0)") })
    }

    /// An item can be any view: here a heading over a row of controls.
    private func group(_ title: String, count: Int) -> UIView {
        let label = UILabel()
        label.text = title
        label.textAlignment = .center
        let row = UIStackView(arrangedSubviews: (1...count).map { control("\($0)") })
        row.spacing = 6
        let stack = UIStackView(arrangedSubviews: [label, row])
        stack.axis = .vertical
        stack.spacing = 4
        return stack
    }

    private func control(_ title: String) -> UIView {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.backgroundColor = .lightGray
        button.widthAnchor.constraint(equalToConstant: 80).isActive = true
        button.heightAnchor.constraint(equalToConstant: 60).isActive = true
        return button
    }
}
