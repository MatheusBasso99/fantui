module Fantui
  module UI
    # A list to choose from (`/theme`, `/layout`, `/delay`): arrows move,
    # typing filters. The editor previews the highlighted item live.
    class Picker
      enum Kind
        Theme
        Layout
        Delay
      end

      record Item, value : String, label : String, hint : String = "",
        swatch : Array(TUI::RGB) = [] of TUI::RGB

      getter kind : Kind
      getter title : String
      getter query = ""
      getter index = 0
      # For the delay: "both", "up" (heating) or "down" (cooling).
      getter scope : String
      # True while typed characters go to the filter (always, outside vim mode).
      property? filtering : Bool

      def initialize(@kind : Kind, @title : String, @items : Array(Item), current : String? = nil,
                     @filtering : Bool = true, @scope : String = "both")
        @index = @items.index { |item| item.value == current } || 0
      end

      def size : Int32
        @items.size
      end

      # The items matching the filter. For the delay, a typed number of
      # seconds that is not on the list is offered too.
      def visible : Array(Item)
        return @items if @query.empty?
        needle = TUI::Themes.normalize(@query)
        found = @items.select do |item|
          TUI::Themes.normalize(item.label).includes?(needle) || TUI::Themes.normalize(item.value).includes?(needle)
        end
        custom_delay.try { |item| found.unshift(item) unless found.any? { |other| other.value == item.value } }
        found
      end

      def current : Item?
        visible[@index]?
      end

      def move(delta : Int32) : Nil
        count = visible.size
        @index = count.zero? ? 0 : (@index + delta) % count
      end

      # Moves without wrapping around (page up/down, first/last).
      def jump(delta : Int32) : Nil
        @index = (@index + delta).clamp(0, Math.max(visible.size - 1, 0))
      end

      def query=(text : String) : Nil
        @query = text
        @index = 0
      end

      def type(char : Char) : Nil
        self.query = @query + char if @query.size < 24
      end

      def erase : Nil
        self.query = @query[0...-1] unless @query.empty?
      end

      private def custom_delay : Item?
        return unless kind.delay? && (seconds = @query.strip.rchop('s').to_i?)
        return unless 0 <= seconds <= Controller::MAX_DELAY
        Item.new(seconds.to_s, "#{seconds} s", "custom")
      end
    end
  end
end
