defmodule CursorCliSdk.ReleasePreparationTest do
  use ExUnit.Case, async: true

  @repo_root Path.expand("../..", __DIR__)
  @forbidden_deps [
    :agent_session_manager,
    :gemini_cli_sdk,
    :claude_agent_sdk,
    :codex_sdk,
    :amp_sdk,
    :antigravity_cli_sdk,
    :inference
  ]

  test "release metadata targets Cursor CLI SDK 0.4.2 on Elixir 1.19" do
    project = Mix.Project.config()

    assert project[:version] == "0.4.2"
    assert project[:elixir] == "~> 1.19"
    assert project[:docs][:source_ref] == "v0.4.2"
    assert project[:homepage_url] == "https://hex.pm/packages/cursor_cli_sdk"
  end

  test "publish mode selects the current cli_subprocess_core from Hex" do
    assert {:cli_subprocess_core, "~> 0.11.0"} =
             List.keyfind(standalone_deps(), :cli_subprocess_core, 0)
  end

  test "package metadata is complete for the first Hex release" do
    package = Mix.Project.config()[:package]

    assert package[:name] == "cursor_cli_sdk"
    assert package[:licenses] == ["MIT"]
    assert package[:maintainers] == ["nshkrdotcom"]
    assert package[:links]["GitHub"] == "https://github.com/nshkrdotcom/cursor_cli_sdk"
    assert package[:links]["Hex"] == "https://hex.pm/packages/cursor_cli_sdk"
    assert package[:links]["HexDocs"] == "https://hexdocs.pm/cursor_cli_sdk"

    assert package[:links]["License"] ==
             "https://github.com/nshkrdotcom/cursor_cli_sdk/blob/main/LICENSE"

    for required <-
          ~w(lib assets guides examples mix.exs README.md LICENSE CHANGELOG.md) do
      assert required in package[:files]
    end

    refute "build_support" in package[:files]

    refute ".formatter.exs" in package[:files]
  end

  test "README and HexDocs use the named 200px release asset" do
    project = Mix.Project.config()
    readme = File.read!(Path.join(@repo_root, "README.md"))
    header = readme |> String.split("\n") |> Enum.take(20) |> Enum.join("\n")

    assert project[:docs][:assets] == %{"assets" => "assets"}
    assert project[:docs][:logo] == "assets/cursor_cli_sdk.svg"
    assert header =~ ~s(src="assets/cursor_cli_sdk.svg")
    assert header =~ ~s(width="200")
    assert header =~ ~s(href="https://github.com/nshkrdotcom/cursor_cli_sdk")
    assert header =~ ~s(href="LICENSE")
    assert length(Regex.scan(~r/img\.shields\.io/, header)) == 2
  end

  test "SDK public implementation exposes no raw Execution Plane modules" do
    for path <- Path.wildcard(Path.join(@repo_root, "lib/**/*.ex")) do
      source = File.read!(path)

      refute source =~ "ExecutionPlane.",
             "raw Execution Plane reference in #{Path.relative_to(path, @repo_root)}"

      refute source =~ "System.get_env",
             "runtime OS environment read in #{Path.relative_to(path, @repo_root)}"

      refute source =~ "System.fetch_env",
             "runtime OS environment read in #{Path.relative_to(path, @repo_root)}"

      refute source =~ "String.to_atom",
             "dynamic atom creation in #{Path.relative_to(path, @repo_root)}"
    end
  end

  test "SDK-direct promotion example does not import ASM" do
    source = File.read!(Path.join(@repo_root, "examples/promotion_path/sdk_direct_cursor.exs"))

    refute source =~ "alias ASM"
    refute source =~ "import ASM"
    refute source =~ "require ASM"
    refute source =~ "ASM."
  end

  test "cursor_cli_sdk does not declare ASM or sibling provider SDK dependencies" do
    declared = standalone_deps() |> Enum.map(&dep_name/1) |> MapSet.new()

    for dep <- @forbidden_deps do
      refute MapSet.member?(declared, dep),
             "cursor_cli_sdk must not declare dependency on #{inspect(dep)}"
    end
  end

  defp dep_name({name, _requirement}), do: name
  defp dep_name({name, _requirement, _opts}), do: name

  defp standalone_deps do
    code =
      "Mix.Project.config()[:deps] |> :erlang.term_to_binary() |> Base.encode64() |> IO.puts()"

    {output, 0} =
      System.cmd("mix", ["run", "--no-start", "--no-compile", "--no-deps-check", "-e", code],
        cd: Path.expand("../..", __DIR__),
        env: [{"MIX_WORKSPACE_OPS_BOOTSTRAP", nil}, {"MIX_EXS", nil}],
        stderr_to_stdout: true
      )

    output |> String.trim() |> Base.decode64!() |> :erlang.binary_to_term()
  end
end
