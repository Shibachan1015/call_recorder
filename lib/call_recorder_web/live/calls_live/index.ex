defmodule CallRecorderWeb.CallsLive.Index do
  use CallRecorderWeb, :live_view

  alias CallRecorder.Calls

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(CallRecorder.PubSub, "calls")
    end

    {:ok, stream(socket, :calls, Calls.list_calls())}
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <h1 class="text-2xl font-bold mb-6">通話録音一覧</h1>

      <div class="bg-white shadow rounded-lg overflow-hidden">
        <table class="min-w-full divide-y divide-gray-200">
          <thead class="bg-gray-50">
            <tr>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">日時</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">発信元</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">着信先</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">状態</th>
              <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase">要約</th>
              <th class="px-6 py-3"></th>
            </tr>
          </thead>
          <tbody id="calls" phx-update="stream" class="bg-white divide-y divide-gray-200">
            <tr :for={{dom_id, call} <- @streams.calls} id={dom_id} class="hover:bg-gray-50">
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                <%= format_datetime(call.inserted_at) %>
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900">
                <%= call.from_number || "-" %>
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900">
                <%= call.to_number || "-" %>
              </td>
              <td class="px-6 py-4 whitespace-nowrap">
                <.status_badge status={call.status} />
              </td>
              <td class="px-6 py-4 text-sm text-gray-500 max-w-xs truncate">
                <%= if call.summary, do: String.slice(call.summary.summary_text || "", 0..60) <> "...", else: "-" %>
              </td>
              <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                <.link navigate={~p"/calls/#{call.id}"} class="text-indigo-600 hover:text-indigo-900">
                  詳細
                </.link>
              </td>
            </tr>
          </tbody>
        </table>

        <div :if={Enum.empty?(@streams.calls |> Enum.to_list())} class="p-8 text-center text-gray-500">
          録音データがありません
        </div>
      </div>
    </div>
    """
  end

  defp status_badge(assigns) do
    color_class =
      case assigns.status do
        "completed" -> "bg-green-100 text-green-800"
        s when s in ["failed", "transcription_failed", "summarization_failed", "download_failed"] ->
          "bg-red-100 text-red-800"
        "pending" -> "bg-gray-100 text-gray-800"
        _ -> "bg-yellow-100 text-yellow-800"
      end

    assigns = assign(assigns, :color_class, color_class)

    ~H"""
    <span class={"px-2 inline-flex text-xs leading-5 font-semibold rounded-full #{@color_class}"}>
      <%= status_label(@status) %>
    </span>
    """
  end

  defp status_label("pending"), do: "待機中"
  defp status_label("recording"), do: "録音中"
  defp status_label("transcribing"), do: "文字起こし中"
  defp status_label("summarizing"), do: "要約中"
  defp status_label("completed"), do: "完了"
  defp status_label("failed"), do: "失敗"
  defp status_label("download_failed"), do: "DL失敗"
  defp status_label("transcription_failed"), do: "文字起こし失敗"
  defp status_label("summarization_failed"), do: "要約失敗"
  defp status_label(status), do: status

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M")
  end

  @impl true
  def handle_info({:call_updated, call}, socket) do
    {:noreply, stream_insert(socket, :calls, call)}
  end
end
