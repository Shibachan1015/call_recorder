defmodule CallRecorder.Repo do
  use Ecto.Repo,
    otp_app: :call_recorder,
    adapter: Ecto.Adapters.Postgres
end
