package com.darbikhir.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.info.Contact;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class OpenApiConfig {

    public static final String BEARER_AUTH_SCHEME = "bearerAuth";

    @Bean
    public OpenAPI darbikhirOpenApi() {
        return new OpenAPI()
                .info(new Info()
                        .title("DarBikhir Authentication & User Profile API")
                        .version("v1")
                        .description("Authentication prototype for DarBikhir using Keycloak OAuth2/OIDC (PKCE for Flutter) "
                                + "and PostgreSQL user profile storage. Protected endpoints require a valid Bearer JWT access token.")
                        .contact(new Contact().name("DarBikhir Engineering")))
                .addSecurityItem(new SecurityRequirement().addList(BEARER_AUTH_SCHEME))
                .components(new Components()
                        .addSecuritySchemes(BEARER_AUTH_SCHEME, new SecurityScheme()
                                .name(BEARER_AUTH_SCHEME)
                                .type(SecurityScheme.Type.HTTP)
                                .scheme("bearer")
                                .bearerFormat("JWT")
                                .description("Keycloak OAuth2/OIDC access token")));
    }
}
