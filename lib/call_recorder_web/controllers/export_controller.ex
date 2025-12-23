defmodule CallRecorderWeb.ExportController do
  use CallRecorderWeb, :controller

  alias CallRecorder.Calls

  def transcript_txt(conn, %{"call_id" => call_id}) do
    call = Calls.get_call_with_details!(call_id)

    case call.transcript do
      nil ->
        conn
        |> put_flash(:error, "文字起こしがありません")
        |> redirect(to: ~p"/calls/#{call_id}")

      transcript ->
        filename = "transcript_#{call.call_sid}.txt"
        content = build_transcript_content(call, transcript)

        conn
        |> put_resp_content_type("text/plain; charset=utf-8")
        |> put_resp_header("content-disposition", ~s[attachment; filename="#{filename}"])
        |> send_resp(200, content)
    end
  end

  def summary_pdf(conn, %{"call_id" => call_id}) do
    call = Calls.get_call_with_details!(call_id)

    case call.summary do
      nil ->
        conn
        |> put_flash(:error, "要約がありません")
        |> redirect(to: ~p"/calls/#{call_id}")

      summary ->
        filename = "summary_#{call.call_sid}.html"
        html_content = build_summary_html(call, summary)

        conn
        |> put_resp_content_type("text/html; charset=utf-8")
        |> put_resp_header("content-disposition", ~s[attachment; filename="#{filename}"])
        |> send_resp(200, html_content)
    end
  end

  defp build_transcript_content(call, transcript) do
    """
    ====================================
    通話録音 文字起こし
    ====================================

    通話SID: #{call.call_sid}
    発信元: #{call.from_number || "-"}
    着信先: #{call.to_number || "-"}
    日時: #{Calendar.strftime(call.inserted_at, "%Y-%m-%d %H:%M:%S")}

    ------------------------------------
    文字起こし内容
    ------------------------------------

    #{transcript.full_text || ""}

    ====================================
    """
  end

  defp build_summary_html(call, summary) do
    actions_html =
      case summary.actions_json do
        %{"actions" => actions} when is_list(actions) and length(actions) > 0 ->
          items = Enum.map(actions, fn action -> "<li>#{escape_html(action)}</li>" end)
          "<h2>アクションアイテム</h2><ul>#{Enum.join(items)}</ul>"

        _ ->
          "<p><em>アクションアイテムはありません</em></p>"
      end

    """
    <!DOCTYPE html>
    <html lang="ja">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>通話要約 - #{call.call_sid}</title>
      <style>
        body {
          font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
          max-width: 800px;
          margin: 0 auto;
          padding: 2rem;
          line-height: 1.6;
        }
        h1 { color: #333; border-bottom: 2px solid #333; padding-bottom: 0.5rem; }
        h2 { color: #555; margin-top: 2rem; }
        .meta { background: #f5f5f5; padding: 1rem; border-radius: 8px; margin: 1rem 0; }
        .meta dt { font-weight: bold; color: #666; }
        .meta dd { margin: 0 0 0.5rem 0; }
        .summary { background: #fff; padding: 1rem; border-left: 4px solid #007bff; margin: 1rem 0; }
        ul { padding-left: 1.5rem; }
        li { margin: 0.5rem 0; }
        @media print {
          body { padding: 0; }
          .no-print { display: none; }
        }
      </style>
    </head>
    <body>
      <h1>通話要約</h1>

      <div class="meta">
        <dl>
          <dt>通話SID</dt>
          <dd>#{escape_html(call.call_sid)}</dd>
          <dt>発信元</dt>
          <dd>#{escape_html(call.from_number || "-")}</dd>
          <dt>着信先</dt>
          <dd>#{escape_html(call.to_number || "-")}</dd>
          <dt>日時</dt>
          <dd>#{Calendar.strftime(call.inserted_at, "%Y-%m-%d %H:%M:%S")}</dd>
        </dl>
      </div>

      <h2>要約</h2>
      <div class="summary">
        <p>#{escape_html(summary.summary_text || "")}</p>
      </div>

      #{actions_html}

      <p class="no-print"><em>このファイルをPDFとして保存するには、ブラウザの「印刷」機能から「PDFとして保存」を選択してください。</em></p>
    </body>
    </html>
    """
  end

  defp escape_html(nil), do: ""

  defp escape_html(text) when is_binary(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end

  defp escape_html(other), do: escape_html(to_string(other))
end
