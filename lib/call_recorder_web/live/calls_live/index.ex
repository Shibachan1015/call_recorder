defmodule CallRecorderWeb.CallsLive.Index do
  use CallRecorderWeb, :live_view

  alias CallRecorder.Calls

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(CallRecorder.PubSub, "calls")
    end

    {:ok,
     socket
     |> assign(:page_title, "通話一覧")
     |> assign(:filters, default_filters())
     |> assign(:form, to_form(default_filters(), as: :filters))
     |> load_calls()}
  end

  defp default_filters do
    %{
      "phone_number" => "",
      "status" => "",
      "date_from" => "",
      "date_to" => "",
      "search_text" => ""
    }
  end

  defp load_calls(socket) do
    filters = socket.assigns.filters
    calls = Calls.list_calls_filtered(atomize_keys(filters))
    stream(socket, :calls, calls, reset: true)
  end

  defp atomize_keys(map) do
    Map.new(map, fn {k, v} ->
      key =
        if is_binary(k) do
          String.to_existing_atom(k)
        else
          k
        end

      {key, v}
    end)
  rescue
    ArgumentError -> map
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="space-y-6">
        <h1 class="text-2xl font-bold">通話録音一覧</h1>

        <div class="card bg-base-100 shadow">
          <div class="card-body">
            <h2 class="card-title text-lg">検索・フィルター</h2>
            <.form for={@form} id="filter-form" phx-change="filter" phx-submit="filter">
              <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-5 gap-4">
                <div class="form-control">
                  <label class="label">
                    <span class="label-text">電話番号</span>
                  </label>
                  <input
                    type="text"
                    name="filters[phone_number]"
                    value={@form[:phone_number].value}
                    placeholder="電話番号で検索..."
                    class="input input-bordered w-full"
                  />
                </div>
                <div class="form-control">
                  <label class="label">
                    <span class="label-text">状態</span>
                  </label>
                  <select name="filters[status]" class="select select-bordered w-full">
                    <option value="">全て</option>
                    <option
                      :for={{label, value} <- status_options()}
                      value={value}
                      selected={@form[:status].value == value}
                    >
                      {label}
                    </option>
                  </select>
                </div>
                <div class="form-control">
                  <label class="label">
                    <span class="label-text">開始日</span>
                  </label>
                  <input
                    type="date"
                    name="filters[date_from]"
                    value={@form[:date_from].value}
                    class="input input-bordered w-full"
                  />
                </div>
                <div class="form-control">
                  <label class="label">
                    <span class="label-text">終了日</span>
                  </label>
                  <input
                    type="date"
                    name="filters[date_to]"
                    value={@form[:date_to].value}
                    class="input input-bordered w-full"
                  />
                </div>
                <div class="form-control">
                  <label class="label">
                    <span class="label-text">テキスト検索</span>
                  </label>
                  <input
                    type="text"
                    name="filters[search_text]"
                    value={@form[:search_text].value}
                    placeholder="文字起こし・要約を検索..."
                    class="input input-bordered w-full"
                  />
                </div>
              </div>
              <div class="flex justify-end gap-2 mt-4">
                <button type="button" phx-click="clear_filters" class="btn btn-ghost">
                  クリア
                </button>
              </div>
            </.form>
          </div>
        </div>

        <div class="card bg-base-100 shadow overflow-hidden">
          <div class="overflow-x-auto">
            <table class="table table-zebra">
              <thead>
                <tr>
                  <th>日時</th>
                  <th>発信元</th>
                  <th>着信先</th>
                  <th>状態</th>
                  <th>要約</th>
                  <th></th>
                </tr>
              </thead>
              <tbody id="calls" phx-update="stream">
                <tr :for={{dom_id, call} <- @streams.calls} id={dom_id} class="hover">
                  <td class="text-sm">
                    {format_datetime(call.inserted_at)}
                  </td>
                  <td>
                    {call.from_number || "-"}
                  </td>
                  <td>
                    {call.to_number || "-"}
                  </td>
                  <td>
                    <.status_badge status={call.status} />
                  </td>
                  <td class="max-w-xs truncate">
                    {if call.summary,
                      do: String.slice(call.summary.summary_text || "", 0..60) <> "...",
                      else: "-"}
                  </td>
                  <td>
                    <.link navigate={~p"/calls/#{call.id}"} class="btn btn-ghost btn-sm">
                      詳細
                    </.link>
                  </td>
                </tr>
              </tbody>
            </table>
            <div id="empty-state" class="hidden only:block p-8 text-center text-base-content/60">
              録音データがありません
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def handle_event("filter", %{"filters" => filters}, socket) do
    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:form, to_form(filters, as: :filters))
     |> load_calls()}
  end

  @impl true
  def handle_event("clear_filters", _params, socket) do
    filters = default_filters()

    {:noreply,
     socket
     |> assign(:filters, filters)
     |> assign(:form, to_form(filters, as: :filters))
     |> load_calls()}
  end

  @impl true
  def handle_info({:call_updated, call}, socket) do
    {:noreply, stream_insert(socket, :calls, call)}
  end
end
