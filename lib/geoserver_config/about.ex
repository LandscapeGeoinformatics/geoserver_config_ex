defmodule GeoserverConfig.About do
  @moduledoc """
  Provides server information and a connectivity check for GeoServer.

  ## Example

      conn = GeoserverConfig.Connection.from_env()
      {:ok, %{"GeoServer" => version}} = GeoserverConfig.About.version(conn)
  """

  alias GeoserverConfig.Connection

  @doc """
  Fetches the versions of the GeoServer components.

  ## Returns

    - `{:ok, %{resource_name => version}}` on success, e.g. `%{"GeoServer" => "2.24.1"}`
    - `{:error, {:http_error, status, body}}` on non-200 response
    - `{:error, {:request_failed, message}}` on transport error
  """
  def version(%Connection{} = conn) do
    url = "#{conn.base_url}/about/version.json"

    case Req.get(url, Connection.req_opts(conn) ++ [headers: [{"Accept", "application/json"}]]) do
      {:ok, %Req.Response{status: 200, body: %{"about" => %{"resource" => resources}}}} ->
        {:ok, to_versions(resources)}

      {:ok, %Req.Response{status: 200}} ->
        {:ok, %{}}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, exception} ->
        {:error, {:request_failed, Exception.message(exception)}}
    end
  end

  @doc """
  Checks that GeoServer is reachable and the credentials are accepted.

  ## Returns

    - `:ok` on success
    - `{:error, {:http_error, status, body}}` on non-200 response
    - `{:error, {:request_failed, message}}` on transport error
  """
  def ping(%Connection{} = conn) do
    case version(conn) do
      {:ok, _} -> :ok
      {:error, _} = error -> error
    end
  end

  defp to_versions(resources) when is_map(resources), do: to_versions([resources])

  defp to_versions(resources) when is_list(resources) do
    for %{"@name" => name, "Version" => version} <- resources, into: %{}, do: {name, version}
  end

  defp to_versions(_), do: %{}
end
