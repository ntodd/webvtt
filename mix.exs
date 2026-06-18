defmodule WebVTT.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/ntodd/webvtt"

  def project do
    [
      app: :webvtt,
      version: @version,
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      elixirc_options: [warnings_as_errors: true],
      deps: deps(),
      description: description(),
      package: package(),
      name: "WebVTT",
      source_url: @source_url,
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:nimble_parsec, "~> 1.4"},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end

  defp description do
    "A spec-compliant WebVTT parser and generator."
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url}
    ]
  end

  defp docs do
    [
      main: "WebVTT",
      extras: ["README.md", "LICENSE"]
    ]
  end
end
