package com.darbikhir.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.time.Duration;
import java.util.List;

@ConfigurationProperties(prefix = "app")
public class AppProperties {

    private final Cors cors = new Cors();
    private final Security security = new Security();
    private final Storage storage = new Storage();
    private final Ai ai = new Ai();
    private final Chat chat = new Chat();
    private final Limits limits = new Limits();
    private final Deal deal = new Deal();
    private final Verification verification = new Verification();
    private final Places places = new Places();

    public Cors getCors() {
        return cors;
    }

    public Security getSecurity() {
        return security;
    }

    public Storage getStorage() {
        return storage;
    }

    public Ai getAi() {
        return ai;
    }

    public Chat getChat() {
        return chat;
    }

    public Limits getLimits() {
        return limits;
    }

    public Deal getDeal() {
        return deal;
    }

    public Verification getVerification() {
        return verification;
    }

    public Places getPlaces() {
        return places;
    }

    public static class Cors {
        private List<String> allowedOrigins = List.of("http://localhost:3000", "http://localhost:8081");

        public List<String> getAllowedOrigins() {
            return allowedOrigins;
        }

        public void setAllowedOrigins(List<String> allowedOrigins) {
            this.allowedOrigins = allowedOrigins;
        }
    }

    public static class Security {
        private String audience = "darbikhir-api";
        private String resourceClientId = "darbikhir-api";
        private boolean enforceAudience = true;
        private final Keys keys = new Keys();

        public Keys getKeys() {
            return keys;
        }

        public String getAudience() {
            return audience;
        }

        public void setAudience(String audience) {
            this.audience = audience;
        }

        public String getResourceClientId() {
            return resourceClientId;
        }

        public void setResourceClientId(String resourceClientId) {
            this.resourceClientId = resourceClientId;
        }

        public boolean isEnforceAudience() {
            return enforceAudience;
        }

        public void setEnforceAudience(boolean enforceAudience) {
            this.enforceAudience = enforceAudience;
        }
    }

    /** Public keys of Keycloak. */
    public static class Keys {
        /** Time before the keys are asked again. */
        private Duration cache = Duration.ofMinutes(5);
        /** Time the last known keys stay usable when Keycloak does not answer; longer than a token lives. */
        private Duration outageTolerance = Duration.ofHours(1);
        private Duration timeout = Duration.ofSeconds(2);

        public Duration getCache() {
            return cache;
        }

        public void setCache(Duration cache) {
            this.cache = cache;
        }

        public Duration getOutageTolerance() {
            return outageTolerance;
        }

        public void setOutageTolerance(Duration outageTolerance) {
            this.outageTolerance = outageTolerance;
        }

        public Duration getTimeout() {
            return timeout;
        }

        public void setTimeout(Duration timeout) {
            this.timeout = timeout;
        }
    }

    public static class Storage {
        private String localRoot = "./storage";

        public String getLocalRoot() {
            return localRoot;
        }

        public void setLocalRoot(String localRoot) {
            this.localRoot = localRoot;
        }
    }

    /** Actions allowed per member over one hour, and reports that hide a post before any decision. */
    public static class Limits {
        private int postsPerHour = 5;
        private int postImagesPerHour = 40;
        private int commentsPerHour = 30;
        private int votesPerHour = 300;
        private int communitiesPerHour = 3;
        private int reportsPerHour = 10;
        private int conversationsPerHour = 10;
        private int messagesPerHour = 200;
        private int proposalsPerHour = 20;
        private int documentsPerHour = 20;
        private int aiSearchesPerHour = 30;
        private int chatMessagesPerHour = 40;
        private int placeSearchesPerHour = 300;
        private int reportsBeforeHiding = 50;

        public int getPostsPerHour() {
            return postsPerHour;
        }

        public void setPostsPerHour(int postsPerHour) {
            this.postsPerHour = postsPerHour;
        }

        public int getPostImagesPerHour() {
            return postImagesPerHour;
        }

        public void setPostImagesPerHour(int postImagesPerHour) {
            this.postImagesPerHour = postImagesPerHour;
        }

        public int getVotesPerHour() {
            return votesPerHour;
        }

        public void setVotesPerHour(int votesPerHour) {
            this.votesPerHour = votesPerHour;
        }

        public int getCommunitiesPerHour() {
            return communitiesPerHour;
        }

        public void setCommunitiesPerHour(int communitiesPerHour) {
            this.communitiesPerHour = communitiesPerHour;
        }

        public int getCommentsPerHour() {
            return commentsPerHour;
        }

        public void setCommentsPerHour(int commentsPerHour) {
            this.commentsPerHour = commentsPerHour;
        }

        public int getReportsPerHour() {
            return reportsPerHour;
        }

        public void setReportsPerHour(int reportsPerHour) {
            this.reportsPerHour = reportsPerHour;
        }

        public int getConversationsPerHour() {
            return conversationsPerHour;
        }

        public void setConversationsPerHour(int conversationsPerHour) {
            this.conversationsPerHour = conversationsPerHour;
        }

        public int getMessagesPerHour() {
            return messagesPerHour;
        }

        public void setMessagesPerHour(int messagesPerHour) {
            this.messagesPerHour = messagesPerHour;
        }

        public int getProposalsPerHour() {
            return proposalsPerHour;
        }

        public void setProposalsPerHour(int proposalsPerHour) {
            this.proposalsPerHour = proposalsPerHour;
        }

        public int getDocumentsPerHour() {
            return documentsPerHour;
        }

        public void setDocumentsPerHour(int documentsPerHour) {
            this.documentsPerHour = documentsPerHour;
        }

        public int getAiSearchesPerHour() {
            return aiSearchesPerHour;
        }

        public void setAiSearchesPerHour(int aiSearchesPerHour) {
            this.aiSearchesPerHour = aiSearchesPerHour;
        }

        public int getChatMessagesPerHour() {
            return chatMessagesPerHour;
        }

        public void setChatMessagesPerHour(int chatMessagesPerHour) {
            this.chatMessagesPerHour = chatMessagesPerHour;
        }

        public int getPlaceSearchesPerHour() {
            return placeSearchesPerHour;
        }

        public void setPlaceSearchesPerHour(int placeSearchesPerHour) {
            this.placeSearchesPerHour = placeSearchesPerHour;
        }

        public int getReportsBeforeHiding() {
            return reportsBeforeHiding;
        }

        public void setReportsBeforeHiding(int reportsBeforeHiding) {
            this.reportsBeforeHiding = reportsBeforeHiding;
        }
    }

    public static class Deal {
        /** How long an offer waits for an answer. */
        private Duration offerValidity = Duration.ofDays(3);

        public Duration getOfferValidity() {
            return offerValidity;
        }

        public void setOfferValidity(Duration offerValidity) {
            this.offerValidity = offerValidity;
        }
    }

    public static class Verification {
        /** How long identity documents are kept after a decision. */
        private Duration documentRetention = Duration.ofDays(30);

        public Duration getDocumentRetention() {
            return documentRetention;
        }

        public void setDocumentRetention(Duration documentRetention) {
            this.documentRetention = documentRetention;
        }
    }

    public static class Places {
        /** Search address of a Photon server; empty to search only the known cities and districts. */
        private String photonUrl = "";
        private Duration timeout = Duration.ofSeconds(5);

        public String getPhotonUrl() {
            return photonUrl;
        }

        public void setPhotonUrl(String photonUrl) {
            this.photonUrl = photonUrl;
        }

        public Duration getTimeout() {
            return timeout;
        }

        public void setTimeout(Duration timeout) {
            this.timeout = timeout;
        }
    }

    /** The assistant. An empty address turns it off. */
    public static class Chat {
        private String modelUrl = "";
        private String model = "";
        /** For one answer of the model: the first one also loads it in memory. */
        private Duration timeout = Duration.ofSeconds(90);

        public String getModelUrl() {
            return modelUrl;
        }

        public void setModelUrl(String modelUrl) {
            this.modelUrl = modelUrl;
        }

        public String getModel() {
            return model;
        }

        public void setModel(String model) {
            this.model = model;
        }

        public Duration getTimeout() {
            return timeout;
        }

        public void setTimeout(Duration timeout) {
            this.timeout = timeout;
        }
    }

    public static class Ai {
        private String provider = "rule-based";
        private String llmEndpoint = "";
        private String llmApiKey = "";
        private String llmModel = "";
        private Duration timeout = Duration.ofSeconds(4);

        public String getProvider() {
            return provider;
        }

        public void setProvider(String provider) {
            this.provider = provider;
        }

        public String getLlmEndpoint() {
            return llmEndpoint;
        }

        public void setLlmEndpoint(String llmEndpoint) {
            this.llmEndpoint = llmEndpoint;
        }

        public String getLlmApiKey() {
            return llmApiKey;
        }

        public void setLlmApiKey(String llmApiKey) {
            this.llmApiKey = llmApiKey;
        }

        public String getLlmModel() {
            return llmModel;
        }

        public void setLlmModel(String llmModel) {
            this.llmModel = llmModel;
        }

        public Duration getTimeout() {
            return timeout;
        }

        public void setTimeout(Duration timeout) {
            this.timeout = timeout;
        }
    }
}
