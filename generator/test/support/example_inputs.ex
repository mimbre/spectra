defmodule Spectra.Generator.ExampleInputs do
  @moduledoc false
  # Inputs of the example contract: a teal primary and a yellow error, so the error gets
  # its own on-color, and a kept container.
  use Spectra.Generator.Inputs, contract: Spectra.Generator.ExampleContract

  color :primary, "#00696E", as: :teal
  color :error, "#F2C94C", as: :yellow
  neutral grey(), as: :grey
  darkest "#1E1E1E"

  light primary_container: "#CCF0F0"

  accept :error, on: :surface, ratio: 1.58
  accept :error, on: :error_container, ratio: 1.23
  accept :secondary, on: :secondary_container, ratio: 3.6
end
