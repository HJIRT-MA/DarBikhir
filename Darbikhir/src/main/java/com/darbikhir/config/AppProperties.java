package com.darbikhir.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.List;

@ConfigurationProperties(prefix = "app")
public class AppProperties {

    private final Cors cors = new Cors();
    private final Security security = new Security();
    private final Storage storage = new Storage();
    private final Ai ai = new Ai();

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
        private long maxFileSizeBytes = 5 * 1024 * 1024;

        public String getLocalRoot() {
            return localRoot;
        }

        public void setLocalRoot(String localRoot) {
            this.localRoot = localRoot;
        }

        public long getMaxFileSizeBytes() {
            return maxFileSizeBytes;
        }

        public void setMaxFileSizeBytes(long maxFileSizeBytes) {
            this.maxFileSizeBytes = maxFileSizeBytes;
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
