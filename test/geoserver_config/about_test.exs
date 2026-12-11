defmodule GeoserverConfig.AboutTest do
  use ExUnit.Case, async: true

  import GeoserverConfig.Test.ConnHelper

  alias GeoserverConfig.About

  @body %{
    "about" => %{
      "resource" => [
        %{
          "@name" => "GeoServer",
          "Build-Timestamp" => "11-Dec-2023 14:48",
          "Version" => "2.24.1",
          "Git-Revision" => "abc"
        },
        %{
          "@name" => "GeoTools",
          "Build-Timestamp" => "11-Dec-2023 13:03",
          "Version" => "30.1",
          "Git-Revision" => "def"
        },
        %{"@name" => "GeoWebCache", "Version" => "1.24.1", "Git-Revision" => "ghi"}
      ]
    }
  }

  describe "version/1" do
    test "returns a map of resource name to version" do
      Req.Test.stub(__MODULE__, fn conn ->
        assert conn.method == "GET"
        assert String.ends_with?(conn.request_path, "/about/version.json")
        Req.Test.json(conn, @body)
      end)

      assert {:ok,
              %{"GeoServer" => "2.24.1", "GeoTools" => "30.1", "GeoWebCache" => "1.24.1"} = map} =
               About.version(test_conn(__MODULE__))

      assert map_size(map) == 3
    end

    test "normalises a single resource given as a map" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.json(conn, %{
          "about" => %{"resource" => %{"@name" => "GeoServer", "Version" => "2.24.1"}}
        })
      end)

      assert {:ok, %{"GeoServer" => "2.24.1"} = map} = About.version(test_conn(__MODULE__))
      assert map_size(map) == 1
    end

    test "returns {:error, {:http_error, status, body}} on non-200 response" do
      Req.Test.stub(__MODULE__, fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(401, Jason.encode!(%{"error" => "Unauthorized"}))
      end)

      assert {:error, {:http_error, 401, _}} = About.version(test_conn(__MODULE__))
    end

    test "returns {:error, {:request_failed, _}} on transport error" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.transport_error(conn, :econnrefused)
      end)

      assert {:error, {:request_failed, _}} = About.version(test_conn(__MODULE__))
    end
  end

  describe "ping/1" do
    test "returns :ok when the version request succeeds" do
      Req.Test.stub(__MODULE__, fn conn -> Req.Test.json(conn, @body) end)

      assert :ok = About.ping(test_conn(__MODULE__))
    end

    test "returns the http error on non-200 response" do
      Req.Test.stub(__MODULE__, fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(500, Jason.encode!(%{"error" => "boom"}))
      end)

      assert {:error, {:http_error, 500, _}} = About.ping(test_conn(__MODULE__))
    end

    test "returns the transport error" do
      Req.Test.stub(__MODULE__, fn conn ->
        Req.Test.transport_error(conn, :econnrefused)
      end)

      assert {:error, {:request_failed, _}} = About.ping(test_conn(__MODULE__))
    end
  end

  describe "facade" do
    test "GeoserverConfig.version/1 and ping/1 delegate" do
      Req.Test.stub(__MODULE__, fn conn -> Req.Test.json(conn, @body) end)

      assert {:ok, %{"GeoServer" => "2.24.1"}} = GeoserverConfig.version(test_conn(__MODULE__))
      assert :ok = GeoserverConfig.ping(test_conn(__MODULE__))
    end
  end
end
