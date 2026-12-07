Rails.application.routes.draw do
  devise_for :users
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html
  root to: "scenarios#index"
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  resources :scenarios, only: [ :show ] do
    resources :games, only: [ :create ]
  end

  resources :games, only: [ :show ] do
    member do
      get :play
      post :answer
      get :vocal # page du mode vocal
    end
    resources :messages, only: [ :create ]      # créer un nouveau message (utilisateur, ia guide, ia personnage...)
  end

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
