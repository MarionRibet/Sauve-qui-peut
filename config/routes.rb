Rails.application.routes.draw do
  devise_for :users
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html
  root to: "scenarios#index"
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  resources :scenarios, only: [:show] do
    resources :games, only: [:create]
  end
  
  resources :games, only: [:show] do
    member do
      get :play
      get :play_auto
      get :next_question
      post :answer
      post :voice_answer
    end
  end

  # mp3 de la question lu par Mistral TTS (généré à la volée, mis en cache en BD)
  get "questions/:id/audio" => "questions#audio", as: :question_audio
  # enregistrement vocal de l'utilisateur, stocké en BD
  get "useranswers/:id/audio" => "useranswers#audio", as: :useranswer_audio

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
