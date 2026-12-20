module Fantui
  # The predefined, step-shaped fan curve.
  #
  # The X axis is a fixed list of temperature columns ("<30°C", "40°C" ...
  # "100°C", "100°C<"); a column labelled `N°C` covers `(N-10, N]`.
  # Each column holds one level: `nil` is Auto (macOS decides) and
  # 10..100 is the fan power in percent of its RPM range.
  class Curve
    # Upper bound of every column but the last one, which is open-ended.
    THRESHOLDS = [30, 40, 50, 60, 70, 80, 90, 100]
    COLUMNS    = THRESHOLDS.size + 1
    LEVELS     = [nil, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100] of Int32?
    DEFAULT    = [nil, nil, nil, 20, 40, 60, 80, 100, 100] of Int32?

    getter levels : Array(Int32?)

    def self.label(column : Int32) : String
      case column
      when 0           then "<#{THRESHOLDS.first}°C"
      when COLUMNS - 1 then "#{THRESHOLDS.last}°C<"
      else                  "#{THRESHOLDS[column]}°C"
      end
    end

    def self.level_label(level : Int32?) : String
      level ? "#{level}%" : "Auto"
    end

    def self.valid?(levels : Array(Int32?) | Array(Int32)) : Bool
      levels.size == COLUMNS && levels.all? { |level| LEVELS.includes?(level) }
    end

    def initialize(levels : Array(Int32?) | Array(Int32) = DEFAULT)
      raise ArgumentError.new("invalid curve: #{levels}") unless Curve.valid?(levels)
      @levels = levels.map(&.as(Int32?))
    end

    def [](column : Int32) : Int32?
      @levels[column]
    end

    # One step up the level scale (Auto -> 10% -> ... -> 100%).
    def raise_level(column : Int32) : Bool
      step(column, +1)
    end

    def lower_level(column : Int32) : Bool
      step(column, -1)
    end

    def reset : Nil
      @levels = DEFAULT.dup
    end

    def replace(levels : Array(Int32?)) : Nil
      raise ArgumentError.new("invalid curve: #{levels}") unless Curve.valid?(levels)
      @levels = levels.dup
    end

    # The column a temperature falls in: `N°C` covers `(N-10, N]`.
    def self.column_of(temperature : Float64) : Int32
      THRESHOLDS.index { |limit| temperature <= limit } || COLUMNS - 1
    end

    # Target RPM for a level: 0% is the fan's minimum, 100% its maximum.
    def self.rpm_for(level : Int32, min : Float64, max : Float64) : Float64
      min + (max - min) * level.clamp(0, 100) / 100.0
    end

    private def step(column : Int32, delta : Int32) : Bool
      index = LEVELS.index(@levels[column]) || 0
      new_index = (index + delta).clamp(0, LEVELS.size - 1)
      return false if new_index == index
      @levels[column] = LEVELS[new_index]
      true
    end
  end
end
