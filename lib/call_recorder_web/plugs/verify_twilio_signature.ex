defmodule CallRecorderWeb.Plugs.VerifyTwilioSignature do
  @moduledoc """
  Verifies Twilio webhook signatures for security.
  See: https://www.twilio.com/docs/usage/security#validating-requests
  """

  import Plug.Conn
  require Logger

  def init(opts), do: opts

  def call(conn, _opts) do
    twilio_config = Application.get_env(:call_recorder, :twilio)
    auth_token = twilio_config[:auth_token]

    # Skip verification if auth_token is not configured (dev mode)
    if is_nil(auth_token) or auth_token == "" do
      Logger.warning("Twilio signature verification skipped: TWILIO_AUTH_TOKEN not configured")
      conn
    else
      signature = get_req_header(conn, "x-twilio-signature") |> List.first()

      if valid_signature?(conn, auth_token, signature) do
        conn
      else
        Logger.warning("Invalid Twilio signature received")

        conn
        |> put_resp_content_type("text/plain")
        |> send_resp(403, "Invalid Twilio signature")
        |> halt()
      end
    end
  end

  defp valid_signature?(conn, auth_token, signature) when is_binary(signature) do
    url = build_url(conn)
    params = conn.body_params

    expected_signature = compute_signature(auth_token, url, params)

    Plug.Crypto.secure_compare(signature, expected_signature)
  end

  defp valid_signature?(_conn, _auth_token, _signature), do: false

  defp build_url(conn) do
    endpoint_config = Application.get_env(:call_recorder, CallRecorderWeb.Endpoint)
    url_config = endpoint_config[:url] || []

    host = url_config[:host] || "localhost"
    port = url_config[:port]
    scheme = if conn.scheme == :https, do: "https", else: "http"

    port_suffix =
      case {scheme, port} do
        {"https", 443} -> ""
        {"http", 80} -> ""
        {_, nil} -> ""
        {_, p} -> ":#{p}"
      end

    "#{scheme}://#{host}#{port_suffix}#{conn.request_path}"
  end

  defp compute_signature(auth_token, url, params) when is_map(params) do
    # Sort params alphabetically and concatenate
    sorted_params =
      params
      |> Enum.sort_by(fn {k, _v} -> k end)
      |> Enum.map(fn {k, v} -> "#{k}#{v}" end)
      |> Enum.join()

    data = url <> sorted_params

    :crypto.mac(:hmac, :sha, auth_token, data)
    |> Base.encode64()
  end
end
