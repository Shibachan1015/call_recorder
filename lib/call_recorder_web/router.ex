defmodule CallRecorderWeb.Router do
  use CallRecorderWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {CallRecorderWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :twilio do
    plug :accepts, ["xml", "json", "html"]
    plug Plug.Parsers, parsers: [:urlencoded]
    plug CallRecorderWeb.Plugs.VerifyTwilioSignature
  end

  # Twilio webhooks (no CSRF protection - signature verified)
  scope "/twilio/voice", CallRecorderWeb do
    pipe_through :twilio

    post "/inbound", TwilioVoiceController, :inbound
    post "/recording_status", TwilioVoiceController, :recording_status
  end

  scope "/", CallRecorderWeb do
    pipe_through :browser

    # Dashboard (home)
    live "/", DashboardLive, :index

    # Call management LiveViews
    live "/calls", CallsLive.Index, :index
    live "/calls/:id", CallsLive.Show, :show

    # Export routes
    get "/calls/:call_id/export/transcript", ExportController, :transcript_txt
    get "/calls/:call_id/export/summary", ExportController, :summary_pdf

    # Recording file serving
    get "/recordings/:recording_sid", RecordingController, :show
  end

  # Other scopes may use custom stacks.
  # scope "/api", CallRecorderWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:call_recorder, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: CallRecorderWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
