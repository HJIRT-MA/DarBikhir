package com.darbikhir;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;
import org.springframework.boot.persistence.autoconfigure.EntityScan;
import org.springframework.data.jpa.repository.config.EnableJpaRepositories;

@SpringBootApplication
@ConfigurationPropertiesScan
@EntityScan(basePackages = "com.darbikhir.user")
@EnableJpaRepositories(basePackages = "com.darbikhir.user")
public class DarbikhirApplication {

    public static void main(String[] args) {
        SpringApplication.run(DarbikhirApplication.class, args);
    }
}
