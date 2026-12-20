module Fantui
  module UI
    # What the editor shows (`/layout`).
    enum Layout
      Default # cards on top, the curve below
      Full    # cards, the curve and the history
      Curve   # the curve only
      Compact # one status line and the curve
      Side    # the curve with the cards in a sidebar
      Stats   # cards and a tall history, no curve
      Zen     # nothing but the curve: no title, no key hints

      def self.find(name : String) : Layout?
        parse?(name.strip)
      end

      def id : String
        to_s.downcase
      end

      def description : String
        case self
        in .default? then "Cards on top, the curve below"
        in .full?    then "Everything: cards, curve and history"
        in .curve?   then "Curve only"
        in .compact? then "One status line and the curve"
        in .side?    then "Curve with the cards in a sidebar"
        in .stats?   then "Cards and history, no curve"
        in .zen?     then "Just the curve: no title, no key hints"
        end
      end

      # A small drawing of the layout for the picker.
      def sketch : Array(String)
        case self
        in .default?
          ["┌──────────────────────┐",
           "│ fan │ temps │ control│",
           "├──────────────────────┤",
           "│                 ┏━━━ │",
           "│  curve     ┏━━━━┛    │",
           "│ ━━━━━━━━━━━┛         │",
           "└──────────────────────┘"]
        in .full?
          ["┌──────────────────────┐",
           "│ fan │ temps │ control│",
           "├──────────────────────┤",
           "│  curve     ┏━━━━━━━━ │",
           "│ ━━━━━━━━━━━┛         │",
           "├──────────────────────┤",
           "│ history ▂▃▅▇▆▅▃▂▂▃▅▆ │",
           "└──────────────────────┘"]
        in .curve?
          ["┌──────────────────────┐",
           "│                 ┏━━━ │",
           "│  curve     ┏━━━━┛    │",
           "│            ┃         │",
           "│ ━━━━━━━━━━━┛         │",
           "└──────────────────────┘"]
        in .compact?
          ["┌──────────────────────┐",
           "│ rpm · temps · state  │",
           "│                 ┏━━━ │",
           "│  curve     ┏━━━━┛    │",
           "│ ━━━━━━━━━━━┛         │",
           "└──────────────────────┘"]
        in .side?
          ["┌──────────────┬───────┐",
           "│          ┏━━ │ fan   │",
           "│ curve    ┃   ├───────┤",
           "│      ┏━━━┛   │ temps │",
           "│      ┃       ├───────┤",
           "│ ━━━━━┛       │control│",
           "└──────────────┴───────┘"]
        in .stats?
          ["┌──────────────────────┐",
           "│ fan │ temps │ control│",
           "├──────────────────────┤",
           "│ temp ▂▃▅▇▆▅▃▂▂▃▅▆▇▅▃ │",
           "│      ▁▁▂▅▇▇▅▂▁▁▂▃▅▃▂ │",
           "│ fan  ▁▁▁▃▆▇▇▅▂▁▁▁▃▂▁ │",
           "└──────────────────────┘"]
        in .zen?
          ["                        ",
           "                  ┏━━━━ ",
           "   curve     ┏━━━━┛     ",
           "             ┃          ",
           "  ━━━━━━━━━━━┛          ",
           "                        "]
        end
      end
    end
  end
end
