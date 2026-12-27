package com.darbikhir.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.List;

@ConfigurationProperties(prefix = "app")
public class AppProperties {

    private final Cors cors = new Cors();
    private final Security security = new Security();
    private final Storage storage = new Storage();
    private final Ai ai = new Ai();
    private final Limits limits = new Limits();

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

    public Limits getLimits() {
        return limits;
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
        private int commentsPerHour = 30;
        private int reportsPerHour = 10;
        private int conversationsPerHour = 10;
        private int messagesPerHour = 200;
        private int reportsBeforeHiding = 50;

        public int getPostsPerHour() {
            return postsPerHour;
        }

        public void setPostsPerHour(int postsPerHour) {
            this.postsPerHour = postsPerHour;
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

        public int getReportsBeforeHiding() {
            return reportsBeforeHiding;
        }

        public void setReportsBeforeHiding(int reportsBeforeHiding) {
            this.reportsBeforeHiding = reportsBeforeHiding;
        }
    }

    public static class Ai {
        private String provider = "rule-based";
        private String llmEndpoint = "";
        private String llmApiKey = "";
        private String llmModel = "";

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
    }
}
