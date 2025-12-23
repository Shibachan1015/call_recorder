defmodule CallRecorderWeb.DashboardLive do
  use CallRecorderWeb, :live_view

  alias CallRecorder.Calls

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(CallRecorder.PubSub, "calls")
    end

    {:ok,
     socket
     |> assign(:page_title, "ダッシュボード")
     |> assign_statistics()
     |> assign_recent_calls()}
  end

  defp assign_statistics(socket) do
    assign(socket, :stats, Calls.get_call_statistics())
  end

  defp assign_recent_calls(socket) do
    assign(socket, :recent_calls, Calls.recent_calls(5))
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="space-y-8">
        <h1 class="text-2xl font-bold">通話録音ダッシュボード</h1>

        <div class="stats stats-vertical lg:stats-horizontal shadow w-full">
          <div class="stat">
            <div class="stat-figure text-primary">
              <.icon name="hero-calendar" class="size-8" />
            </div>
            <div class="stat-title">本日の通話</div>
            <div class="stat-value text-primary">{@stats.today}</div>
          </div>

          <div class="stat">
            <div class="stat-figure text-success">
              <.icon name="hero-check-circle" class="size-8" />
            </div>
            <div class="stat-title">完了</div>
            <div class="stat-value text-success">{@stats.completed}</div>
          </div>

          <div class="stat">
            <div class="stat-figure text-warning">
              <.icon name="hero-clock" class="size-8" />
            </div>
            <div class="stat-title">処理中</div>
            <div class="stat-value text-warning">{@stats.pending}</div>
          </div>

          <div class="stat">
            <div class="stat-figure text-error">
              <.icon name="hero-exclamation-triangle" class="size-8" />
            </div>
            <div class="stat-title">失敗</div>
            <div class="stat-value text-error">{@stats.failed}</div>
          </div>

          <div class="stat">
            <div class="stat-figure text-info">
              <.icon name="hero-archive-box" class="size-8" />
            </div>
            <div class="stat-title">総通話数</div>
            <div class="stat-value text-info">{@stats.total}</div>
          </div>
        </div>

        <div class="flex gap-4">
          <.link navigate={~p"/calls"} class="btn btn-primary">
            <.icon name="hero-list-bullet" class="size-5" /> 通話一覧を見る
          </.link>
        </div>

        <div class="card bg-base-100 shadow-xl">
          <div class="card-body">
            <h2 class="card-title">最近の通話</h2>
            <div class="overflow-x-auto">
              <table class="table table-zebra">
                <thead>
                  <tr>
                    <th>日時</th>
                    <th>発信元</th>
                    <th>着信先</th>
                    <th>状態</th>
                    <th></th>
                  </tr>
                </thead>
                <tbody id="recent-calls">
                  <tr
                    :for={call <- @recent_calls}
                    :if={@recent_calls != []}
                    id={"recent-call-#{call.id}"}
                  >
                    <td class="text-sm">{format_datetime(call.inserted_at)}</td>
                    <td>{call.from_number || "-"}</td>
                    <td>{call.to_number || "-"}</td>
                    <td><.status_badge status={call.status} /></td>
                    <td>
                      <.link navigate={~p"/calls/#{call.id}"} class="btn btn-ghost btn-sm">
                        詳細
                      </.link>
                    </td>
                  </tr>
                </tbody>
              </table>
              <div :if={@recent_calls == []} class="text-center py-8 text-base-content/60">
                通話データがありません
              </div>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def handle_info({:call_updated, _call}, socket) do
    {:noreply,
     socket
     |> assign_statistics()
     |> assign_recent_calls()}
  end
end
