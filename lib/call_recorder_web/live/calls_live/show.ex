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

    {:ok,
     socket
     |> assign(:page_title, "通話詳細")
     |> assign(:call, call)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="space-y-6">
        <div class="flex items-center gap-4">
          <.link navigate={~p"/calls"} class="btn btn-ghost btn-sm">
            <.icon name="hero-arrow-left" class="size-4" /> 一覧に戻る
          </.link>
        </div>

        <div class="card bg-base-100 shadow">
          <div class="card-body">
            <div class="flex justify-between items-start">
              <h1 class="card-title text-2xl">通話詳細</h1>
              <.status_badge status={@call.status} />
            </div>

            <div class="grid grid-cols-1 md:grid-cols-2 gap-4 mt-4">
              <div>
                <div class="text-sm text-base-content/60">発信元</div>
                <div class="text-lg font-medium">{@call.from_number || "-"}</div>
              </div>
              <div>
                <div class="text-sm text-base-content/60">着信先</div>
                <div class="text-lg font-medium">{@call.to_number || "-"}</div>
              </div>
              <div>
                <div class="text-sm text-base-content/60">日時</div>
                <div class="text-lg font-medium">{format_datetime(@call.inserted_at)}</div>
              </div>
              <div>
                <div class="text-sm text-base-content/60">通話SID</div>
                <div class="text-sm font-mono text-base-content/70">{@call.call_sid}</div>
              </div>
            </div>

            <div :if={String.contains?(@call.status, "failed")} class="mt-4">
              <button phx-click="reprocess" class="btn btn-primary">
                <.icon name="hero-arrow-path" class="size-4" /> 再処理
              </button>
            </div>
          </div>
        </div>

        <div :if={recording = List.first(@call.recordings)} class="card bg-base-100 shadow">
          <div class="card-body">
            <h2 class="card-title">録音</h2>
            <audio :if={recording.local_path} controls class="w-full">
              <source src={~p"/recordings/#{recording.recording_sid}"} type="audio/wav" />
              お使いのブラウザは音声再生に対応していません。
            </audio>
            <p :if={!recording.local_path} class="text-base-content/60">
              録音ファイルがありません
            </p>
            <p class="text-sm text-base-content/60 mt-2">
              長さ: {format_duration(recording.duration)}
            </p>
          </div>
        </div>

        <div class="card bg-base-100 shadow">
          <div class="card-body">
            <div class="flex justify-between items-center">
              <h2 class="card-title">文字起こし</h2>
              <a
                :if={@call.transcript}
                href={~p"/calls/#{@call.id}/export/transcript"}
                class="btn btn-outline btn-sm"
                download
              >
                <.icon name="hero-arrow-down-tray" class="size-4" /> TXTダウンロード
              </a>
            </div>
            <div :if={@call.transcript} class="prose max-w-none mt-4">
              <p class="whitespace-pre-wrap">{@call.transcript.full_text}</p>
            </div>
            <p :if={!@call.transcript} class="text-base-content/60">
              文字起こしがありません
            </p>
          </div>
        </div>

        <div class="card bg-base-100 shadow">
          <div class="card-body">
            <div class="flex justify-between items-center">
              <h2 class="card-title">要約</h2>
              <a
                :if={@call.summary}
                href={~p"/calls/#{@call.id}/export/summary"}
                class="btn btn-outline btn-sm"
                download
              >
                <.icon name="hero-arrow-down-tray" class="size-4" /> PDFダウンロード
              </a>
            </div>
            <div :if={@call.summary} class="mt-4">
              <p class="mb-4">{@call.summary.summary_text}</p>

              <div :if={actions = get_actions(@call.summary)} class="mt-4">
                <h3 class="font-medium mb-2">アクションアイテム:</h3>
                <ul class="list-disc list-inside space-y-1">
                  <li :for={action <- actions}>{action}</li>
                </ul>
              </div>
              <p :if={!get_actions(@call.summary)} class="text-sm text-base-content/60">
                アクションアイテムはありません
              </p>
            </div>
            <p :if={!@call.summary} class="text-base-content/60">要約がありません</p>
          </div>
        </div>
      </div>
    </Layouts.app>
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

  defp format_duration(nil), do: "-"

  defp format_duration(seconds) do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}:#{String.pad_leading(Integer.to_string(secs), 2, "0")}"
  end

  defp get_actions(%{actions_json: %{"actions" => actions}})
       when is_list(actions) and length(actions) > 0 do
    actions
  end

  defp get_actions(_), do: nil
end
