Rails.application.routes.draw do
  namespace :api do
    resources :documents, only: [:index, :show, :create] do
      member do
        get :graph      # GET  /api/documents/:id/graph      -> nodes+edges for the frontend graph view
        get :issues      # GET  /api/documents/:id/issues     -> IQ engine findings
        post :query      # POST /api/documents/:id/query      -> conversational connectivity/impact query
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
