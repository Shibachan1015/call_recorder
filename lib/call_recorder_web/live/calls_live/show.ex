defmodule CallRecorderWeb.CallsLive.Show do
  use CallRecorderWeb, :live_view

  alias CallRecorder.Calls
  alias CallRecorder.Workers.{DownloadRecordingWorker, TranscribeWorker, SummarizeWorker}

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    call = Calls.get_call_with_details!(id)

    if connected?(socket) do
      Phoenix.PubSub.subscribe(CallRecorder.PubSub, "call:#{id}")
    end

    {:ok, assign(socket, call: call)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <.link navigate={~p"/calls"} class="text-indigo-600 hover:underline mb-4 inline-block">
        &larr; 一覧に戻る
      </.link>

      <div class="bg-white shadow rounded-lg p-6 mb-6">
        <div class="flex justify-between items-start mb-4">
          <h1 class="text-2xl font-bold">通話詳細</h1>
          <.status_badge status={@call.status} />
        </div>

        <div class="grid grid-cols-2 gap-4 mb-6">
          <div>
            <dt class="text-sm font-medium text-gray-500">発信元</dt>
            <dd class="mt-1 text-lg text-gray-900"><%= @call.from_number || "-" %></dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500">着信先</dt>
            <dd class="mt-1 text-lg text-gray-900"><%= @call.to_number || "-" %></dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500">日時</dt>
            <dd class="mt-1 text-lg text-gray-900">
              <%= format_datetime(@call.inserted_at) %>
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500">通話SID</dt>
            <dd class="mt-1 text-sm text-gray-600 font-mono"><%= @call.call_sid %></dd>
          </div>
        </div>

        <button
          :if={String.contains?(@call.status, "failed")}
          phx-click="reprocess"
          class="bg-indigo-600 text-white px-4 py-2 rounded hover:bg-indigo-700"
        >
          再処理
        </button>
      </div>

      <!-- Recording Player -->
      <div :if={recording = List.first(@call.recordings)} class="bg-white shadow rounded-lg p-6 mb-6">
        <h2 class="text-xl font-semibold mb-4">録音</h2>
        <audio :if={recording.local_path} controls class="w-full">
          <source src={~p"/recordings/#{recording.recording_sid}"} type="audio/wav" />
          お使いのブラウザは音声再生に対応していません。
        </audio>
        <p :if={!recording.local_path} class="text-gray-500">録音ファイルがありません</p>
        <p class="text-sm text-gray-500 mt-2">
          長さ: <%= format_duration(recording.duration) %>
        </p>
      </div>

      <!-- Transcript -->
      <div class="bg-white shadow rounded-lg p-6 mb-6">
        <h2 class="text-xl font-semibold mb-4">文字起こし</h2>
        <div :if={@call.transcript} class="prose max-w-none">
          <p class="text-gray-700 whitespace-pre-wrap"><%= @call.transcript.full_text %></p>
        </div>
        <p :if={!@call.transcript} class="text-gray-500">文字起こしがありません</p>
      </div>

      <!-- Summary -->
      <div class="bg-white shadow rounded-lg p-6">
        <h2 class="text-xl font-semibold mb-4">要約</h2>
        <div :if={@call.summary}>
          <p class="text-gray-700 mb-4"><%= @call.summary.summary_text %></p>

          <div :if={actions = get_actions(@call.summary)} class="mt-4">
            <h3 class="font-medium text-gray-900 mb-2">アクションアイテム:</h3>
            <ul class="list-disc list-inside text-gray-700 space-y-1">
              <li :for={action <- actions}><%= action %></li>
            </ul>
          </div>
          <p :if={!get_actions(@call.summary)} class="text-sm text-gray-500">
            アクションアイテムはありません
          </p>
        </div>
        <p :if={!@call.summary} class="text-gray-500">要約がありません</p>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("reprocess", _params, socket) do
    call = socket.assigns.call
    recording = List.first(call.recordings)

    if recording do
      cond do
        recording.status in ["pending", "pending_download", "download_failed"] ->
          %{recording_id: recording.id}
          |> DownloadRecordingWorker.new()
          |> Oban.insert()

        is_nil(call.transcript) or call.status == "transcription_failed" ->
          %{recording_id: recording.id}
          |> TranscribeWorker.new()
          |> Oban.insert()

        is_nil(call.summary) or call.status == "summarization_failed" ->
          %{call_id: call.id}
          |> SummarizeWorker.new()
          |> Oban.insert()

        true ->
          :ok
      end
    end

    {:noreply, put_flash(socket, :info, "再処理を開始しました")}
  end

  @impl true
  def handle_info({:call_updated, call}, socket) do
    {:noreply, assign(socket, call: call)}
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
    <span class={"px-2 py-1 inline-flex text-xs leading-5 font-semibold rounded-full #{@color_class}"}>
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
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  defp format_duration(nil), do: "-"

  defp format_duration(seconds) do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}:#{String.pad_leading(Integer.to_string(secs), 2, "0")}"
  end

  defp get_actions(%{actions_json: %{"actions" => actions}}) when is_list(actions) and length(actions) > 0 do
    actions
  end

  defp get_actions(_), do: nil
end
