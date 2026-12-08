defmodule GetInTouch.MixProject do
  use Mix.Project

  def project do
    [
      app: :get_in_touch,
      version: "1.0.0",
      source_url: "https://github.com/weljoda/get-in-touch",
      package: [licenses: ["MIT"], links: %{"GitHub" => "https://github.com/weljoda/get-in-touch"}],
      elixir: "~> 1.17",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      compilers: [:phoenix_live_view] ++ Mix.compilers(),
      listeners: [Phoenix.CodeReloader],
      usage_rules: usage_rules()
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {GetInTouch.Application, []},
      extra_applications: [:logger, :runtime_tools, :xmerl]
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  # Specifies which paths to compile per environment.
  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:phoenix, "~> 1.8.17"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      # No LiveView in this app: the dependency provides HEEx function components (Phoenix.Component).
      {:phoenix_live_view, "~> 1.2.0"},
      {:lazy_html, ">= 0.1.0", only: :test},
      {:phoenix_test, "~> 0.14.0", only: :test, runtime: false},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:heroicons,
       github: "tailwindlabs/heroicons", tag: "v2.2.0", sparse: "optimized", app: false, compile: false, depth: 1},
      {:swoosh, "~> 1.16"},
      {:gen_smtp, "~> 1.3"},
      {:mjml_eex, "~> 0.13.0"},
      {:req, "~> 0.5"},
      {:remote_ip, "~> 1.3"},
      {:hammer, "~> 7.6"},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:gettext, "~> 1.0"},
      {:localize, "~> 1.12"},
      {:localize_web, "~> 1.7"},
      {:tz, "~> 0.28.4"},
      {:jason, "~> 1.2"},
      {:bandit, "~> 1.5"},

      # Dev tools
      {:tidewave, "~> 0.9.2", only: :dev},
      {:usage_rules, "~> 1.3", only: :dev},

      # Checks run by `mix precommit`
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:ex_slop, "~> 0.4.5", only: [:dev, :test], runtime: false},
      {:styler, "~> 1.12", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.19.0", only: [:dev, :test], runtime: false, warn_if_outdated: true},
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false},
      {:ex_dna, "~> 1.5", only: [:dev, :test], runtime: false}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "localize.download_locales", "assets.setup", "assets.build"],
      "assets.setup": ["esbuild.install --if-missing"],
      "assets.build": ["compile", "esbuild get_in_touch", "esbuild get_in_touch_css"],
      "assets.deploy": [
        "esbuild get_in_touch --minify",
        "esbuild get_in_touch_css --minify",
        "phx.digest"
      ],
      precommit: [
        "compile --warnings-as-errors",
        "deps.unlock --unused",
        # Retired Hex packages, and known vulnerabilities (mix_audit fetches the
        # advisory database from GitHub, so it needs the network).
        "cmd mix hex.audit",
        "deps.audit",
        "format",
        "credo --strict",
        "sobelow --exit",
        # Detection tuning lives in .ex_dna.exs. The --max-clones ratchet fails only
        # when duplication grows past the baseline: lower it, never raise it.
        "ex_dna --max-clones 0",
        "test"
      ]
    ]
  end

  # `mix usage_rules.sync` writes the rules of these packages into AGENTS.md,
  # below the hand-written project section. `:usage_rules` brings its own
  # elixir and otp sub-rules (listing them again duplicates the sections).
  # No LiveView or Ecto rules: the app uses neither.
  defp usage_rules do
    [
      file: "AGENTS.md",
      usage_rules: [:usage_rules, "phoenix:phoenix", "phoenix:html"]
    ]
  end
end
